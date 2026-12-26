# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

# spotify - auth: the OAuth2 settings, the scopes, redirect URIs, the
# sign-in and the clients. The grants are the core `oauth` module's.
# Spliced into spotify.j via include.

/**
 * The scopes a sign-in may ask for. The SDK-only `streaming` and
 * `app-remote-control` are left out (the deck never plays audio), and so are
 * the Open Access ones.
 */
export def const SCOPES as list of string init [
    "ugc-image-upload",
    "user-read-playback-state",
    "user-modify-playback-state",
    "user-read-currently-playing",
    "playlist-read-private",
    "playlist-read-collaborative",
    "playlist-modify-private",
    "playlist-modify-public",
    "user-follow-modify",
    "user-follow-read",
    "user-read-playback-position",
    "user-top-read",
    "user-read-recently-played",
    "user-library-modify",
    "user-library-read",
    "user-read-email",
    "user-read-private"
];

# a client id: 32 lower-case hex digits
def const CLIENT_ID_PATTERN as string init '^[0-9a-f]{32}$';

# a private-use redirect scheme, named like a reverse domain
def const APP_SCHEME as string init '^[a-z][a-z0-9+-]*(\.[a-z][a-z0-9+-]*)+$';

/**
 * The OAuth2 settings for an application's own token (the client
 * credentials grant): catalog calls only, no user data.
 *
 * @param clientId {string} the client id from the Developer Dashboard
 * @param clientSecret {string} the client secret; never ship it in a program others run
 * @return {oauth.Config} the settings
 * @throws {SpotifyError} kind "spotify", reason `input`, for a malformed id or an empty secret
 * @example
 *   def c as spotify.Client init spotify.appClient(spotify.appConfig($id, $secret));
 */
export func appConfig(clientId as string, clientSecret as string) as oauth.Config {
    if ($clientSecret == "") {
        bad("the client credentials grant needs the client secret");
    }
    return configAt(ACCOUNTS_URL, $clientId, $clientSecret, []);
}

/**
 * The OAuth2 settings for a user's sign-in: the authorization code grant
 * with PKCE, as a public client (no secret).
 *
 * @param clientId {string} the client id from the Developer Dashboard
 * @param scopes {list of string} the scopes the program needs, each one of `SCOPES`; [] for
 *   the public profile only
 * @return {oauth.Config} the settings
 * @throws {SpotifyError} kind "spotify", reason `input`, for a malformed id or an unknown scope
 * @example
 *   def cfg as oauth.Config init spotify.userConfig($id,
 *       ["user-read-playback-state", "user-modify-playback-state"]);
 */
export func userConfig(clientId as string, scopes as list of string) as oauth.Config {
    return configAt(ACCOUNTS_URL, $clientId, "", $scopes);
}

/**
 * The OAuth2 settings on another accounts service: a test server.
 *
 * @param accountsUrl {string} the base URL; its `/authorize` and `/api/token` are used
 * @param clientId {string} the client id
 * @param clientSecret {string} the client secret; "" for a public client
 * @param scopes {list of string} the scopes, each one of `SCOPES`
 * @return {oauth.Config} the settings
 * @throws {SpotifyError} kind "spotify", reason `input`, for a URL that is not https (http only to
 *   this machine), a malformed id, a secret with a space, or an unknown scope
 */
export func configAt(
    accountsUrl as string,
    clientId as string,
    clientSecret as string,
    scopes as list of string) as oauth.Config {
    def base as string init trimmed($accountsUrl);
    if (not urlOk($base) or strings.contains($base, "?")) {
        bad("the accounts URL is https:// (http:// only to this machine) without a query, got " +
            shownUrl($accountsUrl));
    }
    if (not regex.matches(CLIENT_ID_PATTERN, $clientId)) {
        bad("a client id is 32 hex digits, got " + shown($clientId));
    }
    if (regex.matches(SPACE_OR_CONTROL, $clientSecret)) {
        bad("the client secret holds a space or control character");
    }
    def seen as list of string init [];
    for (def s in $scopes) {
        if (not lists.contains(SCOPES, $s)) {
            bad("not a scope this deck asks for: " + shown($s));
        }
        if (not lists.contains($seen, $s)) {
            $seen[] = $s;
        }
    }
    return oauth.Config{
        tokenUrl: $base + "/api/token",
        deviceUrl: "",
        authorizeUrl: $base + "/authorize",
        clientId: $clientId,
        clientSecret: $clientSecret,
        scope: strings.join($seen, " ")
    };
}

/**
 * Whether Spotify accepts a redirect URI: https; plain http only on the
 * loopback literals `127.0.0.1` and `[::1]` with a port, 1 to 65535
 * (`localhost` is refused); or a private-use scheme named like a reverse domain
 * (`com.example.app:/callback`). No fragment, user part or white space.
 *
 * @param redirectUri {string} the redirect URI
 * @return {bool} whether it is accepted
 * @example
 *   spotify.isValidRedirect("http://127.0.0.1:8000/callback");   # true
 *   spotify.isValidRedirect("http://localhost:8000/callback");   # false
 */
export func isValidRedirect(redirectUri as string) as bool {
    if (regex.matches(SPACE_OR_CONTROL, $redirectUri) or strings.contains($redirectUri, "#")) {
        return false;
    }
    def u as uri.Uri;
    try {
        $u = uri.parse($redirectUri);
    } catch (e) {
        return false;
    }
    if ($u.user != "" or strings.contains($u.host, "@")) {
        return false;
    }
    def scheme as string init strings.lower($u.scheme);
    if ($scheme == "https") {
        return $u.host != "" and ($u.port == "" or portOk($u.port));
    }
    if ($scheme == "http") {
        return ($u.host == "127.0.0.1" or $u.host == "[::1]") and portOk($u.port) and
            not strings.contains($u.path, "%");
    }
    return regex.matches(APP_SCHEME, $scheme) and $u.host == "";
}

# portOk reports whether a URI's port is a TCP port, 1 to 65535.
func portOk(port as string) {
    return regex.matches('^[0-9]{1,5}$', $port) and convert.toInt($port) >= 1 and
        convert.toInt($port) <= 65535;
}

/**
 * Start a user's sign-in: the authorization code grant with PKCE (S256, a
 * fresh verifier and `state` each time). Open `url` of the result in the
 * user's browser, catch the redirect with `oauth.awaitCode` (a loopback
 * `httpd` server) or `oauth.codeFromRedirect`, then trade the code with
 * `oauth.exchangeCode` and hand the token to `userClient`.
 *
 * @param cfg {oauth.Config} settings from `userConfig`
 * @param redirectUri {string} a redirect URI registered in the Developer Dashboard
 * @return {oauth.AuthRequest} the sign-in in progress
 * @throws {SpotifyError} kind "spotify", reason `input`, for a redirect URI Spotify refuses (see
 *   `isValidRedirect`)
 * @example
 *   def srv as httpd.Server init httpd.listen("127.0.0.1:8000");
 *   def req as oauth.AuthRequest init spotify.authorize($cfg, "http://127.0.0.1:8000/callback");
 *   io.printf("open %s\n", $req.url);
 *   def tok as oauth.Token init oauth.exchangeCode($cfg, $req, oauth.awaitCode($req, $srv));
 */
export func authorize(cfg as oauth.Config, redirectUri as string) as oauth.AuthRequest {
    if (not isValidRedirect($redirectUri)) {
        bad("Spotify takes an https redirect URI, http only on 127.0.0.1 or [::1] with a port " +
            "(not localhost), or an app scheme such as com.example.app:/callback; got " +
            shownUrl($redirectUri));
    }
    return oauth.authorize($cfg, $redirectUri);
}

# newClient builds a client on a fresh token store, its options checked.
func newClient(cfg as oauth.Config, t as oauth.Token, appOnly as bool, o as Options) {
    def store as kv.Store init kv.open();
    kv.set($store, TOKEN_KEY, json.encode(checkToken($t)), 0);
    return Client{
        apiUrl: $o.apiUrl,
        config: $cfg,
        appOnly: $appOnly,
        tokens: $store,
        tokenFile: $o.tokenFile,
        market: $o.market,
        options: $o
    };
}

/**
 * A client acting as the application itself: a token from the client
 * credentials grant, acquired again when it expires. It reaches the catalog
 * (search and lookups), never a user's data or the player.
 *
 * @param cfg {oauth.Config} settings from `appConfig`
 * @param opts? {Options} the API URL, market, token file, timeouts, caps and retries
 * @return {Client} the client
 * @throws {SpotifyError} kind "spotify", reason `input`, for settings without a secret or bad
 *   options (checked before the token is asked for)
 * @throws {oauth.OAuthError} kind "oauth" when the token endpoint refuses (`invalid_client`, ...)
 * @example
 *   def c as spotify.Client init spotify.appClient(spotify.appConfig($id, $secret));
 *   def at as spotify.Client init spotify.appClient($cfg, spotify.Options{market: "AT"});
 */
export func appClient(cfg as oauth.Config, opts? as Options) as Client {
    if ($cfg.clientSecret == "") {
        bad("an application client needs the client secret");
    }
    def o as Options init checkedOptions($opts);
    return newClient($cfg, oauth.clientCredentials($cfg), true, $o);
}

/**
 * A client for a signed-in user, with a token from `oauth.exchangeCode` (or
 * one saved earlier). When the token expires, or Spotify answers 401, the
 * client refreshes it; a new refresh token in the reply replaces the old one.
 *
 * @param cfg {oauth.Config} the settings the token was issued under
 * @param token {oauth.Token} the token
 * @param opts? {Options} the API URL, market, token file, timeouts, caps and retries
 * @return {Client} the client
 * @throws {SpotifyError} kind "spotify", reason `input`, for a token without an access token or
 *   bad options
 * @example
 *   def c as spotify.Client init spotify.userClient($cfg, $tok);
 */
export func userClient(cfg as oauth.Config, token as oauth.Token, opts? as Options) as Client {
    return newClient($cfg, $token, false, checkedOptions($opts));
}

/**
 * A client for a signed-in user whose token is in a file written by
 * `oauth.save`. Renewed tokens are saved back to it: `path` is the token
 * file, whatever `opts.tokenFile` says.
 *
 * @param cfg {oauth.Config} the settings the token was issued under
 * @param path {string} the token file
 * @param opts? {Options} the API URL, market, timeouts, caps and retries
 * @return {Client} the client
 * @throws {SpotifyError} kind "spotify", reason `input`, for bad options
 * @throws {oauth.OAuthError} kind "oauth" when the file is missing or not a saved token
 * @example
 *   def c as spotify.Client init spotify.fromTokenFile($cfg, "spotify-token.json");
 */
export func fromTokenFile(cfg as oauth.Config, path as string, opts? as Options) as Client {
    def o as Options init checkedOptions($opts);
    $o.tokenFile = $path;
    return newClient($cfg, oauth.load($path), false, $o);
}

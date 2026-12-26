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

# an app's redirect scheme named like a reverse domain, which may stand before
# a path alone (`com.example.app:/callback`)
def const DOMAIN_SCHEME as string init '^[a-z][a-z0-9+-]*(\.[a-z][a-z0-9+-]*)+$';

# any app's redirect scheme, for the form `my-app-login://callback`
def const APP_SCHEME as string init '^[a-z][a-z0-9+.-]*$';

# what follows `://` in that form
def const APP_HOST as string init '^[A-Za-z0-9._-]+$';

# the redirect URI core `oauth` is given in place of one it refuses
def const STAND_IN as string init "com.example.app:/callback";

# schemes with a meaning of their own, which no app may claim
def const TAKEN_SCHEMES as list of string init [
    "about",
    "blob",
    "data",
    "file",
    "ftp",
    "javascript",
    "mailto",
    "tel",
    "vbscript",
    "ws",
    "wss"
];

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
 * (`localhost` is refused); or an app's own scheme, as `my-app-login://callback`
 * or, named like a reverse domain, `com.example.app:/callback`. No fragment,
 * user part or white space, and no port after an app scheme.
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
    if ($u.port != "" or lists.contains(TAKEN_SCHEMES, $scheme)) {
        return false;
    }
    if ($u.host == "") {
        return regex.matches(DOMAIN_SCHEME, $scheme);
    }
    return regex.matches(APP_SCHEME, $scheme) and regex.matches(APP_HOST, $u.host);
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
 * `exchangeCode` and hand the token to `userClient`.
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
 *   def tok as oauth.Token init spotify.exchangeCode($cfg, $req, oauth.awaitCode($req, $srv));
 */
export func authorize(cfg as oauth.Config, redirectUri as string) as oauth.AuthRequest {
    if (not isValidRedirect($redirectUri)) {
        bad("Spotify takes an https redirect URI, http only on 127.0.0.1 or [::1] with a port " +
            "(not localhost), or an app scheme such as my-app-login://callback; got " +
            shownUrl($redirectUri));
    }
    if (coreTakes($redirectUri)) {
        return oauth.authorize($cfg, $redirectUri);
    }
    return withRedirect(oauth.authorize($cfg, STAND_IN), $redirectUri);
}

# coreTakes reports whether core `oauth` accepts a redirect URI that
# `isValidRedirect` accepts: all but an app scheme without a dot.
func coreTakes(redirectUri as string) {
    def scheme as string init strings.lower(uri.parse($redirectUri).scheme);
    return lists.contains(["https", "http"], $scheme) or regex.matches(DOMAIN_SCHEME, $scheme);
}

# withRedirect is a sign-in with another redirect URI: core `oauth` takes only
# app schemes named like a reverse domain, Spotify any. The verifier and state
# stay, and the later steps read the URI from the request.
func withRedirect(req as oauth.AuthRequest, redirectUri as string) {
    def at as int init strings.indexOf($req.url, "?") + 1;
    def params as map of string to string init uri.parseQuery($req.url[$at..]);
    $params["redirect_uri"] = $redirectUri;
    def out as oauth.AuthRequest init $req;
    $out.url = $req.url[..$at] + uri.buildQuery($params);
    $out.redirectUri = $redirectUri;
    return $out;
}

/**
 * Trade the code of a sign-in for the user's token, the last step after
 * `authorize`. Works for every redirect URI `authorize` takes;
 * `oauth.exchangeCode` refuses an app scheme without a dot
 * (`my-app-login://callback`).
 *
 * @param cfg {oauth.Config} the settings `authorize` got
 * @param req {oauth.AuthRequest} the sign-in, from `authorize`
 * @param code {string} the code, from `oauth.codeFromRedirect` or `oauth.awaitCode`
 * @return {oauth.Token} the token, for `userClient`
 * @throws {oauth.OAuthError} kind "oauth" when the token endpoint refuses (`invalid_grant`, ...)
 * @throws {SpotifyError} kind "spotify", reason `input` for an empty code or a redirect URI
 *   Spotify refuses, `reply` for a malformed reply
 * @example
 *   def code as string init oauth.codeFromRedirect($req, $redirected);
 *   def c as spotify.Client init spotify.userClient(
 *       $cfg, spotify.exchangeCode($cfg, $req, $code));
 */
export func exchangeCode(
    cfg as oauth.Config,
    req as oauth.AuthRequest,
    code as string) as oauth.Token {
    if ($code == "") {
        bad("the authorization code is empty");
    }
    if (not isValidRedirect($req.redirectUri)) {
        bad("not a redirect URI Spotify takes: " + shownUrl($req.redirectUri));
    }
    if (coreTakes($req.redirectUri)) {
        return oauth.exchangeCode($cfg, $req, $code);
    }
    if (not urlOk($cfg.tokenUrl)) {
        bad("the token URL is not https (http only to this machine): " + shownUrl($cfg.tokenUrl));
    }
    def form as map of string to string init {
        "grant_type": "authorization_code",
        "code": $code,
        "redirect_uri": $req.redirectUri,
        "client_id": $cfg.clientId,
        "code_verifier": $req.verifier
    };
    if ($cfg.clientSecret != "") {
        $form["client_secret"] = $cfg.clientSecret;
    }
    # `once` reads only the client's options
    def c as Client;
    $c.options.tlsOptions = $cfg.tlsOptions;
    def r as Reply init once(
        $c,
        "POST",
        $cfg.tokenUrl,
        {"Content-Type": "application/x-www-form-urlencoded", "Accept": "application/json"},
        uri.buildQuery($form),
        "the code exchange");
    return tokenFromReply($r);
}

# tokenFromReply is the token in a token endpoint's reply, checked as core
# `oauth` checks one; a refusal is an `oauth.OAuthError`.
func tokenFromReply(r as Reply) {
    def what as string init "the code exchange";
    def node as json.Value;
    try {
        $node = json.decode($r.body);
    } catch (e) {
        if ($e.kind == "limit") {
            throw $e;
        }
        $node = json.decode("null");
    }
    if ($r.status != 200) {
        def code as string init plain(tokenField($node, "error"), REASON_SHOWN);
        def why as string init plain(tokenField($node, "error_description"), REASON_SHOWN);
        def message as string init "the token endpoint answered HTTP " +
            convert.toString($r.status);
        if ($code != "") {
            $message = $code;
        }
        if ($why != "") {
            $message = $message + ": " + $why;
        }
        throw oauth.OAuthError{
            kind: "oauth",
            message: $message,
            errorCode: $code,
            description: $why,
            status: $r.status
        };
    }
    def access as string init tokenField($node, "access_token");
    def kind as string init tokenField($node, "token_type");
    if ($access == "" or $kind == "") {
        malformed($what, "no access_token or token_type");
    }
    def expiresAt as int init 0;
    if (json.has($node, "/expires_in")) {
        if (json.typeOf($node, "/expires_in") != "int" or
            not regex.matches('^[1-9][0-9]{0,8}$', json.encode(json.get($node, "/expires_in")))) {
            malformed($what, "expires_in is not a number of seconds");
        }
        $expiresAt = time.unix(time.now()) + json.asInt($node, "/expires_in");
    }
    return oauth.Token{
        accessToken: $access,
        tokenType: $kind,
        refreshToken: tokenField($node, "refresh_token"),
        scope: tokenField($node, "scope"),
        expiresAt: $expiresAt,
        idToken: "",
        extra: {}
    };
}

# tokenField is a string member of a token reply, "" when it is missing or not
# a string.
func tokenField(node as json.Value, name as string) {
    if (json.typeOf($node) != "map" or not json.has($node, "/" + $name) or
        json.typeOf($node, "/" + $name) != "string") {
        return "";
    }
    return json.asString($node, "/" + $name);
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

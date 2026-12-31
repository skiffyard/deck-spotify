# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

# spotify - core: the settings, the client, the error, one request with its
# deadline, cap, token and retries, `call`, the JSON readers and paging.
# Spliced into spotify.j via include.

/** The `kind` of every error the deck throws itself. */
export def const ERROR_KIND as string init "spotify";

/** The Web API base URL. */
export def const API_URL as string init "https://api.spotify.com/v1";

/** The accounts service: the authorization page and the token endpoint. */
export def const ACCOUNTS_URL as string init "https://accounts.spotify.com";

/** The largest reply read, in bytes: 4 MiB. */
export def const REPLY_LIMIT as int init 4194304;

/** The idle timeout of each request (every read), in milliseconds. */
export def const TIMEOUT_MS as int init 30000;

/** How long one request may take in all, in milliseconds. */
export def const REQUEST_TIMEOUT_MS as int init 60000;

# The longest deadline `task.waitTimeout` takes, and the longest sleep.
def const MAX_TIMER_MS as int init 9223372036854;

/** Attempts of one request: a rate-limited one, a GET answered 5xx, one never sent. */
export def const MAX_ATTEMPTS as int init 5;

/** The most one request waits between its attempts in all, in milliseconds. */
export def const MAX_WAIT_MS as int init 60000;

/** The first wait between attempts when the service names none, in milliseconds. */
export def const BACKOFF_MS as int init 1000;

/** The most items a listing asked for all of (`most` 0) collects. */
export def const MAX_ITEMS as int init 10000;

/** The most pages one listing follows. */
export def const MAX_PAGES as int init 1000;

/**
 * How a client talks to the service, for `appClient`, `userClient` and
 * `fromTokenFile`. Set only the fields you change (`spotify.Options{market:
 * "AT"}`): every other field keeps its default. A cap or deadline of 0 is its
 * default too, `math.MAX_INT` lifts it, a negative number is refused.
 *
 * @field apiUrl {string} the Web API base URL with its version: a test server or a proxy;
 *   `http://` only to this machine ("" for `API_URL`)
 * @field market {string} the market sent with catalog, library and playlist requests, so Spotify
 *   answers with what is playable there: an ISO 3166-1 alpha-2 code (`AT`), `from_token` for the
 *   signed-in user's country, or "" for none
 * @field tokenFile {string} where every renewed token is saved (`oauth.save`: owner-only,
 *   replaced atomically); "" for nowhere. One file belongs to one process: another would keep a
 *   refresh token this one has already spent
 * @field timeoutMs {int} the idle timeout of each request
 * @field requestTimeoutMs {int} the deadline of each request
 * @field replyLimit {int} the largest reply, in bytes
 * @field maxItems {int} the most items a listing of everything collects
 * @field maxAttempts {int} attempts of one request, 1 for no retry
 * @field maxWaitMs {int} the most one request waits between attempts
 * @field backoffMs {int} the first wait when the service names none
 * @field tlsOptions {net.TLSOptions} certificate checking for the Web API requests; token
 *   requests use the `tlsOptions` of the `oauth.Config`
 */
export def struct Options {
    apiUrl as string init API_URL,
    market as string init "",
    tokenFile as string init "",
    timeoutMs as int init TIMEOUT_MS,
    requestTimeoutMs as int init REQUEST_TIMEOUT_MS,
    replyLimit as int init REPLY_LIMIT,
    maxItems as int init MAX_ITEMS,
    maxAttempts as int init MAX_ATTEMPTS,
    maxWaitMs as int init MAX_WAIT_MS,
    backoffMs as int init BACKOFF_MS,
    tlsOptions as net.TLSOptions init net.TLSOptions{}
};

/**
 * A connection to the Web API. Build it with `appClient`, `userClient` or
 * `fromTokenFile`, which check the `Options` and copy `apiUrl`, `market` and
 * `tokenFile` into it. Copies share the token: a renewal made through one is
 * seen by all, and only one renewal runs at a time.
 *
 * @field apiUrl {string} the Web API base URL, without trailing slashes
 * @field config {oauth.Config} the OAuth2 settings, for renewing the token
 * @field appOnly {bool} whether the token comes from the client credentials grant
 * @field tokens {kv.Store} the current token, shared by copies
 * @field tokenFile {string} where a renewed token is saved; "" for nowhere
 * @field market {string} the market sent with catalog requests; "" for none
 * @field options {Options} timeouts, caps and retries
 */
export def struct Client {
    apiUrl as string,
    config as oauth.Config,
    appOnly as bool,
    tokens as kv.Store,
    tokenFile as string init "",
    market as string init "",
    options as Options
};

/**
 * A failed Spotify request or a refused input. Every error of kind
 * `"spotify"` is one, so its fields are safe to read once the kind matches.
 *
 * @field kind {string} always `"spotify"` (`ERROR_KIND`)
 * @field message {string} `spotify: <request>: HTTP <status>: <detail>`, or what went wrong
 * @field reason {string} what failed, one word: `input`, `reply`, `bad-request`, `auth`,
 *   `forbidden`, `premium`, `no-device`, `not-found`, `rate-limited`, `quota`, `refused` or
 *   `token-file` (a renewed token could not be saved)
 * @field status {int} the HTTP status; 0 when the failure is not a refused request
 * @field detail {string} Spotify's `error.message` (or the accounts service's `error` and
 *   `error_description`), cleaned: an echoed `Bearer` / `Basic` credential, token or client
 *   secret replaced by `[redacted]`, then cut to 300 characters of printable ASCII (anything else
 *   `?`); "" when it sent none
 * @field apiReason {string} Spotify's `error.reason` (`QUOTA_EXCEEDED`, a player's
 *   `PREMIUM_REQUIRED`, ...), cut to 80 characters of printable ASCII; "" when it sent none
 * @field retryAfter {int} milliseconds the service asked to wait (`Retry-After`); 0 when it named
 *   none
 */
export def struct SpotifyError {
    kind as string,
    message as string,
    reason as string,
    status as int,
    detail as string,
    apiReason as string,
    retryAfter as int
};

# A reply: status, lower-case headers, the body as text.
def struct Reply {
    status as int,
    headers as map of string to string,
    body as string
};

# One page of a listing: its items (JSON null items left out), the next
# page's URL ("" at the end) and the total Spotify reports (0 without one).
# `size` counts the items sent, nulls included.
def struct Page {
    items as list of json.Value,
    size as int,
    next as string,
    total as int
};

# How much of a caller's or the service's string a message shows, and how
# much of a route.
def const SHOWN as int init 80;
def const REASON_SHOWN as int init 300;
def const ROUTE_SHOWN as int init 200;

# The longest single wait between attempts without a Retry-After.
def const MAX_BACKOFF_MS as int init 30000;

# A Retry-After of whole seconds, and the longest one read (its milliseconds
# still fit an int); a longer one counts as this.
def const SECONDS_PATTERN as string init '^[0-9]+$';
def const MAX_RETRY_AFTER_S as int init 999999999999999;

# White space and control characters, which no URL, id or token holds.
def const SPACE_OR_CONTROL as string init '[\x00-\x20\x7f-\x9f]';

# The hosts the API may be plain http on: a test server on this machine.
def const LOOPBACK as list of string init ["127.0.0.1", "localhost", "[::1]"];

# The GET statuses tried again: the service's own transient failures.
def const TRANSIENT as list of int init [500, 502, 503, 504];

# The kv key of the current token.
def const TOKEN_KEY as string init "token";

# --- errors -----------------------------------------------------------------

# fail throws the SpotifyError of a local check or a malformed reply.
func fail(reason as string, message as string) {
    throw SpotifyError{
        kind: ERROR_KIND,
        message: "spotify: " + $message,
        reason: $reason,
        status: 0,
        detail: "",
        apiReason: "",
        retryAfter: 0
    };
}

# bad refuses a caller's input before anything is sent.
func bad(message as string) {
    fail("input", $message);
}

# malformed refuses a reply that is not what the endpoint documents.
func malformed(what as string, message as string) {
    fail("reply", $what + ": " + $message);
}

# plain cuts a string to `most` characters of printable ASCII (anything else
# becomes `?`), so a message stays one line and carries no terminal escape.
func plain(text as string, most as int) {
    def cut as string init $text;
    def more as string init "";
    if (len($cut) > $most) {
        $cut = $cut[0..$most];
        $more = "...";
    }
    return regex.replace('[^\x20-\x7e]', $cut, "?") + $more;
}

# shown quotes a caller's or the service's string for a message.
func shown(text as string) {
    return "\"" + plain($text, SHOWN) + "\"";
}

# shownUrl quotes a URL for a message, `***` for what stands before an `@`:
# a refused URL may hold a password.
func shownUrl(url as string) {
    return shown(regex.replace('(?s)^([^/]*//)?.*@', $url, '$1***@'));
}

# said names a request for a message: the method and the route, cut.
func said(method as string, route as string) {
    return $method + " " + plain($route, ROUTE_SHOWN);
}

# apiError reads Spotify's error object from a refused reply's body: the
# regular `{"error": {"status", "message", "reason"}}`, or the accounts
# service's `{"error": "...", "error_description": "..."}` ("" each when the
# body has neither).
func apiError(body as string) {
    def out as map of string to string init {"message": "", "reason": ""};
    def doc as json.Value init json.decode("null");
    try {
        $doc = json.decode($body);
    } catch (e) {
        return $out;
    }
    if (json.typeOf($doc, "/error") == "string") {
        $out["message"] = json.asString($doc, "/error");
        if (json.typeOf($doc, "/error_description") == "string") {
            $out["message"] = $out["message"] + ": " + json.asString($doc, "/error_description");
        }
        return $out;
    }
    if (json.typeOf($doc, "/error") != "map") {
        return $out;
    }
    if (json.typeOf($doc, "/error/message") == "string") {
        $out["message"] = json.asString($doc, "/error/message");
    }
    if (json.typeOf($doc, "/error/reason") == "string") {
        $out["reason"] = plain(json.asString($doc, "/error/reason"), SHOWN);
    }
    return $out;
}

# reasonOf is the deck's reason for a refused reply, by its status: a
# player route's 403 and 404 are Spotify's documented "not Premium" and "no
# active device", and a 429 carrying `QUOTA_EXCEEDED` is the developer
# account's quota, not a short rate limit.
func reasonOf(status as int, apiReason as string, player as bool) {
    if ($status == 429 and $apiReason == "QUOTA_EXCEEDED") {
        return "quota";
    }
    if ($player and $status == 403) {
        return "premium";
    }
    if ($player and $status == 404) {
        return "no-device";
    }
    match ($status) {
        when 400 { return "bad-request"; }
        when 401 { return "auth"; }
        when 403 { return "forbidden"; }
        when 404 { return "not-found"; }
        when 429 { return "rate-limited"; }
    }
    return "refused";
}

# isPlayer reports whether a route is a player route (`/me/player...`).
func isPlayer(route as string) {
    return $route == "/me/player" or strings.startsWith($route, "/me/player/") or
        strings.startsWith($route, "/me/player?");
}

# isQuota reports whether a 429 is the account's quota (`QUOTA_EXCEEDED`),
# which is not tried again.
func isQuota(r as Reply) {
    return $r.status == 429 and apiError($r.body)["reason"] == "QUOTA_EXCEEDED";
}

# headerOf is a reply header, "" when absent.
func headerOf(headers as map of string to string, name as string) {
    if (maps.has($headers, $name)) {
        return $headers[$name];
    }
    return "";
}

# hasRetryAfter reports whether a reply names a wait, readable or not.
func hasRetryAfter(headers as map of string to string) {
    return maps.has($headers, "retry-after");
}

# readsRetryAfter reports whether a reply's Retry-After is in whole seconds
# (an HTTP date is not read).
func readsRetryAfter(headers as map of string to string) {
    return regex.matches(SECONDS_PATTERN, strings.trim(headerOf($headers, "retry-after")));
}

# retryAfterMs is a reply's Retry-After in milliseconds, at most
# MAX_RETRY_AFTER_S; 0 without a readable one.
func retryAfterMs(headers as map of string to string) {
    if (not readsRetryAfter($headers)) {
        return 0;
    }
    def digits as string init regex.replace('^0+', strings.trim($headers["retry-after"]), "");
    if ($digits == "") {
        return 0;
    }
    if (len($digits) > 15) {
        return MAX_RETRY_AFTER_S * 1000;
    }
    return convert.toInt($digits) * 1000;
}

# redacted is text from the service with every secret it may echo replaced:
# an `Authorization` value (`Bearer ...`, `Basic ...`) and each of `secrets`
# (the client's tokens and client secret) become `[redacted]`.
func redacted(text as string, secrets as list of string) {
    def out as string init regex.replace(
        '(?i)\b(bearer|basic)\s+[^\s",;]+',
        $text,
        '$1 [redacted]');
    for (def s in $secrets) {
        if (len($s) >= 4) {
            $out = strings.replace($out, $s, "[redacted]");
        }
    }
    return $out;
}

# cleaned is text from the service as an error carries it: secrets redacted,
# then cut to `most` characters of printable ASCII.
func cleaned(text as string, most as int, secrets as list of string) {
    return plain(redacted(strings.trim($text), $secrets), $most);
}

# refused throws the SpotifyError of a reply that is not a success; `player`
# for a player route, `secrets` the strings never to repeat (see `redacted`).
func refused(what as string, r as Reply, player as bool, secrets as list of string) {
    def a as map of string to string init apiError($r.body);
    def detail as string init "";
    if (strings.trim($a["message"]) != "") {
        $detail = cleaned($a["message"], REASON_SHOWN, $secrets);
    }
    def text as string init "HTTP " + convert.toString($r.status);
    if ($detail != "") {
        $text = $text + ": " + $detail;
    }
    if ($a["reason"] != "") {
        $text = $text + " (" + $a["reason"] + ")";
    }
    throw SpotifyError{
        kind: ERROR_KIND,
        message: "spotify: " + $what + ": " + $text,
        reason: reasonOf($r.status, $a["reason"], $player),
        status: $r.status,
        detail: $detail,
        apiReason: $a["reason"],
        retryAfter: retryAfterMs($r.headers)
    };
}

# --- settings -----------------------------------------------------------------

# setting resolves an Options number: 0 is the default.
func setting(value as int, fallback as int) {
    if ($value == 0) {
        return $fallback;
    }
    return $value;
}

# urlOk reports whether a base URL may carry a token: https, or plain http to
# this machine; a host, no user part, no fragment, no space.
func urlOk(url as string) {
    if (regex.matches(SPACE_OR_CONTROL, $url) or strings.contains($url, "#")) {
        return false;
    }
    def u as uri.Uri;
    try {
        $u = uri.parse($url);
    } catch (e) {
        return false;
    }
    if ($u.host == "" or $u.user != "" or strings.contains($u.host, "@")) {
        return false;
    }
    def scheme as string init strings.lower($u.scheme);
    if ($scheme == "https") {
        return true;
    }
    return $scheme == "http" and lists.contains(LOOPBACK, strings.lower($u.host));
}

# trimmed is a URL without its trailing slashes.
func trimmed(url as string) {
    def base as string init $url;
    while (strings.endsWith($base, "/")) {
        $base = $base[0..len($base) - 1];
    }
    return $base;
}

# checkMarket refuses a market that is not a country code, `from_token` or "".
func checkMarket(market as string) {
    if ($market != "" and $market != "from_token" and not regex.matches('^[A-Z]{2}$', $market)) {
        bad("the market is a country code such as AT, from_token, or \"\", got " + shown($market));
    }
    return $market;
}

# checkRequestTimeout refuses a deadline `task.waitTimeout` cannot keep.
func checkRequestTimeout(ms as int) {
    if ($ms < 0 or ($ms > MAX_TIMER_MS and $ms != math.MAX_INT)) {
        bad("Options.requestTimeoutMs is 0 to " + convert.toString(MAX_TIMER_MS) +
            ", or math.MAX_INT for no deadline, got " + convert.toString($ms));
    }
    return $ms;
}

# checkedOptions refuses a client's options before anything is sent: an API
# URL that would send the token in the clear or has a query, a malformed
# market, a negative number, a deadline out of range. It returns them with the base URL trimmed.
func checkedOptions(o as Options) {
    def out as Options init $o;
    if ($out.apiUrl == "") {
        $out.apiUrl = API_URL;
    }
    def base as string init trimmed($out.apiUrl);
    if (not urlOk($base) or strings.contains($base, "?")) {
        bad("the API URL is https:// (http:// only to this machine) without a query, got " +
            shownUrl($o.apiUrl));
    }
    $out.apiUrl = $base;
    checkMarket($o.market);
    def fields as map of string to int init {
        "timeoutMs": $o.timeoutMs,
        "requestTimeoutMs": $o.requestTimeoutMs,
        "replyLimit": $o.replyLimit,
        "maxItems": $o.maxItems,
        "maxAttempts": $o.maxAttempts,
        "maxWaitMs": $o.maxWaitMs,
        "backoffMs": $o.backoffMs
    };
    for (def k in $fields) {
        if ($fields[$k] < 0) {
            bad("Options." + $k + " is 0 (the default) or more, got " +
                convert.toString($fields[$k]));
        }
    }
    checkRequestTimeout($o.requestTimeoutMs);
    return $out;
}

# --- tokens ---------------------------------------------------------------------

# pointerTo is the JSON Pointer of a key under a pointer.
func pointerTo(base as string, key as string) {
    return $base + "/" + strings.replace(strings.replace($key, "~", "~0"), "/", "~1");
}

# tokenOf rebuilds the token the store holds (written by json.encode).
func tokenOf(text as string) {
    def v as json.Value init json.decode($text);
    def extra as map of string to string init {};
    for (def k in json.keys($v, "/extra")) {
        $extra[$k] = json.asString($v, pointerTo("/extra", $k));
    }
    return oauth.Token{
        accessToken: json.asString($v, "/accessToken"),
        tokenType: json.asString($v, "/tokenType"),
        refreshToken: json.asString($v, "/refreshToken"),
        scope: json.asString($v, "/scope"),
        expiresAt: json.asInt($v, "/expiresAt"),
        idToken: json.asString($v, "/idToken"),
        extra: $extra
    };
}

# checkToken refuses a token that cannot authenticate a request.
func checkToken(t as oauth.Token) {
    if ($t.accessToken == "" or regex.matches(SPACE_OR_CONTROL, $t.accessToken)) {
        bad("the token has no access token, or one with a space or control character");
    }
    if ($t.tokenType != "" and strings.lower($t.tokenType) != "bearer") {
        bad("the token is not a bearer token: " + shown($t.tokenType));
    }
    return $t;
}

/**
 * The client's current token, as last renewed: to store it yourself. With a
 * user token, the refresh token in it is the one to keep: Spotify may hand
 * out a new one on every refresh.
 *
 * @param c {Client} the client
 * @return {oauth.Token} the token
 */
export func token(c as Client) as oauth.Token {
    return tokenOf(kv.get($c.tokens, TOKEN_KEY));
}

# secretsOf is what an error message must never repeat: the client's current
# access and refresh tokens and its client secret.
func secretsOf(c as Client) {
    def t as oauth.Token init token($c);
    return [$t.accessToken, $t.refreshToken, $c.config.clientSecret];
}

# saveToken writes a renewed token to the token file and returns why it could
# not, an Error with an empty kind when it could: a generic kind as it is, any
# other failure as ERROR_KIND.
func saveToken(path as string, t as oauth.Token) {
    try {
        oauth.save($path, $t);
    } catch (e) {
        def kind as string init ERROR_KIND;
        if (lists.contains(["limit", "timeout", "closed", "cancelled"], $e.kind)) {
            $kind = $e.kind;
        }
        return Error{
            kind: $kind,
            message: "the renewed token is not saved to \"" + plain($path, REASON_SHOWN) + "\": " +
                plain($e.message, REASON_SHOWN)
        };
    }
    return Error{kind: "", message: ""};
}

# renewed gets a new token (refresh, or client credentials for an
# application), stores it and saves it to the token file, and returns the
# stored token's text. `stale` is the stored text the caller found expired or
# refused. The renewal runs inside `kv.update`, which holds the store's lock:
# a second task that finds the same token stale waits there, then sees the
# first one's renewal instead of the token it read and uses it, so one
# refresh token is never sent twice (Spotify may rotate it, and the second
# use would be refused with `invalid_grant`). The save is under the same lock,
# so the file never falls behind the store. A failed save still stores the
# token, the only good one now, and is thrown after the update; the channel
# carries it out of the callback, whose captures are copies. `oauth.refresh`
# keeps the old refresh token only when the reply carries none.
func renewed(c as Client, stale as string) {
    def cfg as oauth.Config init $c.config;
    def appOnly as bool init $c.appOnly;
    def path as string init $c.tokenFile;
    def unsaved as channel of Error init channel.make(1);
    def after as map of string to string init kv.update(
        $c.tokens,
        [TOKEN_KEY],
        func(cur as map of string to string) as kv.Update {
            if (maps.has($cur, TOKEN_KEY) and $cur[TOKEN_KEY] != $stale) {
                return kv.Update{set: {}, delete: [], ttl: 0};
            }
            def t as oauth.Token init tokenOf($stale);
            def fresh as oauth.Token;
            if ($appOnly) {
                $fresh = oauth.clientCredentials($cfg);
            } elseif ($t.refreshToken != "") {
                $fresh = oauth.refresh($cfg, $t.refreshToken);
            } else {
                fail(
                    "auth",
                    "the access token expired and there is no refresh token: sign in again");
            }
            checkToken($fresh);
            if ($path != "") {
                def failure as Error init saveToken($path, $fresh);
                if ($failure.kind != "") {
                    channel.send($unsaved, $failure);
                }
            }
            return kv.Update{set: {TOKEN_KEY: json.encode($fresh)}, delete: [], ttl: 0};
        });
    if (channel.size($unsaved) > 0) {
        def failure as Error init channel.recv($unsaved);
        if ($failure.kind != ERROR_KIND) {
            throw Error{kind: $failure.kind, message: "spotify: " + $failure.message};
        }
        fail("token-file", $failure.message);
    }
    return $after[TOKEN_KEY];
}

# canRenew reports whether the client can get a new token.
func canRenew(c as Client) {
    if ($c.appOnly) {
        return true;
    }
    return token($c).refreshToken != "";
}

# current is the stored token's text, renewed first when it has expired.
func current(c as Client) {
    def text as string init kv.get($c.tokens, TOKEN_KEY);
    if (oauth.isExpired(tokenOf($text))) {
        return renewed($c, $text);
    }
    return $text;
}

# --- transport -----------------------------------------------------------------

# nowMs is the time in milliseconds.
func nowMs() {
    return time.unixMilliseconds(time.now());
}

# sleepMs waits, at most MAX_TIMER_MS.
func sleepMs(ms as int) {
    if ($ms > 0) {
        time.sleep(time.fromMilliseconds(math.min($ms, MAX_TIMER_MS)));
    }
}

# apiUrl is the URL of a route, refused when the base URL would send the
# token in the clear.
func apiUrl(c as Client, route as string) {
    if (not urlOk($c.apiUrl)) {
        bad("the API URL is not https (http only to this machine): " + shownUrl($c.apiUrl));
    }
    return $c.apiUrl + $route;
}

# routeOf is a URL under the API base as a route, for messages.
func routeOf(c as Client, url as string) {
    if (strings.startsWith($url, $c.apiUrl)) {
        return $url[len($c.apiUrl)..];
    }
    return $url;
}

# backoffMs is the wait before attempt `tries + 1` without a Retry-After: the
# base doubled per attempt, at most MAX_BACKOFF_MS.
func backoffMs(c as Client, tries as int) {
    def wait as int init setting($c.options.backoffMs, BACKOFF_MS);
    def k as int init 1;
    while ($k < $tries and $wait < MAX_BACKOFF_MS) {
        $wait = $wait * 2;
        $k = $k + 1;
    }
    if ($wait > MAX_BACKOFF_MS) {
        return MAX_BACKOFF_MS;
    }
    return $wait;
}

# once sends one request under the client's deadline and cap and returns its
# reply, whatever the status; the body of a refusal that is not UTF-8 is "".
# A socket failure (`net.NetError`), a cancelled task and the generic kinds
# pass on (a cap, a deadline, a reply cut short with the request named); any
# other failure is a malformed reply.
func once(
    c as Client,
    method as string,
    url as string,
    headers as map of string to string,
    body as string,
    what as string) {
    def o as http.Options init http.Options{
        timeoutMs: setting($c.options.timeoutMs, TIMEOUT_MS),
        maxBytes: setting($c.options.replyLimit, REPLY_LIMIT),
        tlsOptions: $c.options.tlsOptions
    };
    # checked again: a copy of a client may have had its options changed
    def total as int init checkRequestTimeout(setting(
        $c.options.requestTimeoutMs,
        REQUEST_TIMEOUT_MS));
    def t as task of http.BytesResponse init spawn {
        return http.sendBytes($method, $url, $headers, encoding.encode("utf-8", $body), $o);
    };
    def r as http.BytesResponse;
    try {
        if ($total == math.MAX_INT) {
            $r = task.wait($t);
        } else {
            $r = task.waitTimeout($t, $total);
        }
    } catch (e) {
        def running as bool init not task.poll($t);
        # no path leaves the request running (cancelling closes its socket)
        task.cancel($t);
        task.discard($t);
        if ($e.kind == "cancelled") {
            throw $e;
        }
        # past the whole-request deadline
        if ($e.kind == "timeout" and $running) {
            throw Error{
                kind: "timeout",
                message: "spotify: " + $what + ": no reply within " + convert.toString($total) +
                    " ms"
            };
        }
        if ($e.kind == "net") {
            throw $e;
        }
        if (lists.contains(["limit", "timeout", "closed"], $e.kind)) {
            throw Error{kind: $e.kind, message: "spotify: " + $what + ": " + $e.message};
        }
        malformed($what, plain($e.message, REASON_SHOWN));
    }
    def content as string init "";
    try {
        $content = encoding.decode("utf-8", $r.body);
    } catch (e) {
        # a proxy's error page: the status still says what happened
        if ($r.status >= 200 and $r.status <= 299) {
            malformed($what, "the reply is not UTF-8");
        }
    }
    return Reply{status: $r.status, headers: $r.headers, body: $content};
}

# waitBefore is the wait before the next attempt after `tries` attempts that
# have waited `waited` ms so far, or -1 when the attempts are spent or the
# reply names a wait the deck cannot read: a shorter wait than the one asked
# for would hammer the service. Past the client's wait budget it throws
# "timeout": the service asked for more time than the caller allowed.
func waitBefore(
    c as Client,
    headers as map of string to string,
    tries as int,
    waited as int,
    what as string) {
    if ($tries >= setting($c.options.maxAttempts, MAX_ATTEMPTS)) {
        return -1;
    }
    def wait as int init backoffMs($c, $tries);
    if (hasRetryAfter($headers)) {
        if (not readsRetryAfter($headers)) {
            return -1;
        }
        $wait = retryAfterMs($headers);
    }
    def budget as int init setting($c.options.maxWaitMs, MAX_WAIT_MS);
    if ($budget != math.MAX_INT and $waited + $wait > $budget) {
        throw Error{
            kind: "timeout",
            message: "spotify: " + $what + ": waiting " + convert.toString($wait) +
                " ms more would pass the " + convert.toString($budget) + " ms wait budget"
        };
    }
    return $wait;
}

# send sends a request until it gets an answer to keep: a 429 is tried again
# (Spotify did not process it) unless it is the account's quota, so is a GET answered 500, 502, 503 or 504 and
# a request that never left this machine; nothing else is sent twice. With
# `auth`, the token goes in the Authorization header, renewed when expired
# and once more after a 401.
func send(
    c as Client,
    method as string,
    url as string,
    headers as map of string to string,
    body as string,
    auth as bool,
    what as string) {
    def tries as int init 0;
    def waited as int init 0;
    def renewedOnce as bool init false;
    def used as string init "";
    def r as Reply;
    while (true) {
        def h as map of string to string init $headers;
        if ($auth) {
            $used = current($c);
            $h["Authorization"] = "Bearer " + tokenOf($used).accessToken;
        }
        $tries = $tries + 1;
        try {
            $r = once($c, $method, $url, $h, $body, $what);
        } catch (e) {
            # refused, unreachable, DNS: nothing reached the service
            if ($e.kind == "net" and not $e.sent) {
                def none as map of string to string init {};
                def wait as int init waitBefore($c, $none, $tries, $waited, $what);
                if ($wait >= 0) {
                    sleepMs($wait);
                    $waited = $waited + $wait;
                    continue;
                }
            }
            throw $e;
        }
        if ($r.status == 401 and $auth and not $renewedOnce and canRenew($c)) {
            renewed($c, $used);
            $renewedOnce = true;
            continue;
        }
        if (($r.status == 429 and not isQuota($r)) or
            ($method == "GET" and lists.contains(TRANSIENT, $r.status))) {
            def wait as int init waitBefore($c, $r.headers, $tries, $waited, $what);
            if ($wait >= 0) {
                sleepMs($wait);
                $waited = $waited + $wait;
                continue;
            }
        }
        break;
    }
    return $r;
}

# decoded parses a reply's JSON; JSON null for an empty body.
func decoded(body as string, what as string) {
    def v as json.Value init json.decode("null");
    if (strings.trim($body) == "") {
        return $v;
    }
    try {
        $v = json.decode($body);
    } catch (e) {
        if ($e.kind == "limit") {
            throw $e;
        }
        malformed($what, "the reply is not JSON");
    }
    return $v;
}

# exchange sends an authenticated request to a URL under the API base and
# returns its JSON, a status other than 2xx refused.
func exchange(c as Client, method as string, url as string, body as string, what as string) {
    def headers as map of string to string init {"Accept": "application/json"};
    if ($body != "") {
        $headers["Content-Type"] = "application/json";
    }
    def r as Reply init send($c, $method, $url, $headers, $body, true, $what);
    if ($r.status < 200 or $r.status > 299) {
        refused($what, $r, isPlayer(routeOf($c, $url)), secretsOf($c));
    }
    return decoded($r.body, $what);
}

# api sends an authenticated request to a route and decodes the reply.
func api(c as Client, method as string, route as string, body as string) {
    return exchange($c, $method, apiUrl($c, $route), $body, said($method, $route));
}

# queryOf renders query parameters, each key and value percent-encoded but
# for the commas of a list (`ids=a,b`, as Spotify's reference writes them),
# in insertion order; "" for none, else with the leading `?`.
func queryOf(params as map of string to string) {
    def parts as list of string init [];
    for (def k in $params) {
        $parts[] = uri.encode($k) + "=" + strings.replace(uri.encode($params[$k]), "%2C", ",");
    }
    if (len($parts) == 0) {
        return "";
    }
    return "?" + strings.join($parts, "&");
}

# marketed adds the client's market to query parameters, when it has one
# (checked again: a copy of a client may have had its field changed).
func marketed(c as Client, params as map of string to string) {
    def out as map of string to string init $params;
    if (checkMarket($c.market) != "") {
        $out["market"] = $c.market;
    }
    return $out;
}

/**
 * Call any Web API endpoint with the client's token: the escape hatch for
 * what the deck has no function for. Retries, renewal and errors as for the
 * typed calls.
 *
 * @param c {Client} the client
 * @param method {string} `GET`, `POST`, `PUT` or `DELETE`
 * @param route {string} the path under the API base URL, query included (`/me/top/artists?limit=5`)
 * @param body {string} the JSON body; "" for none
 * @return {json.Value} the reply; JSON null when it is empty
 * @throws {SpotifyError} kind "spotify": reason `input` for a bad method, route or body, else the
 *   refusal's reason
 * @example
 *   def top as json.Value init spotify.call($c, "GET", "/me/top/artists?limit=5", "");
 */
export func call(c as Client, method as string, route as string, body as string) as json.Value {
    def verb as string init strings.upper($method);
    if (not lists.contains(["GET", "POST", "PUT", "DELETE"], $verb)) {
        bad("the method is GET, POST, PUT or DELETE, got " + shown($method));
    }
    if (not strings.startsWith($route, "/") or strings.startsWith($route, "//") or
        regex.matches('[\x00-\x20\x7f-\x9f#]', $route)) {
        bad("a route starts with one / and holds no space, # or control character: " +
            shown($route));
    }
    if ($body != "") {
        try {
            json.decode($body);
        } catch (e) {
            if ($e.kind == "limit") {
                throw $e;
            }
            bad("the body is not JSON");
        }
    }
    return api($c, $verb, $route, $body);
}

# --- JSON readers ----------------------------------------------------------------

# text reads an optional string: "" when absent or null, refused when another type.
func text(v as json.Value, ptr as string, what as string) {
    def t as string init json.typeOf($v, $ptr);
    if ($t == "missing" or $t == "null") {
        return "";
    }
    if ($t != "string") {
        malformed($what, $ptr + " is not a string");
    }
    return json.asString($v, $ptr);
}

# required reads a string that must be there and not be empty.
func required(v as json.Value, ptr as string, what as string) {
    if (json.typeOf($v, $ptr) != "string" or json.asString($v, $ptr) == "") {
        malformed($what, "the reply has no " + $ptr);
    }
    return json.asString($v, $ptr);
}

# number reads an optional non-negative int: 0 when absent or null.
func number(v as json.Value, ptr as string, what as string) {
    def t as string init json.typeOf($v, $ptr);
    if ($t == "missing" or $t == "null") {
        return 0;
    }
    if ($t != "int") {
        malformed($what, $ptr + " is not an integer");
    }
    def n as int init 0;
    try {
        $n = json.asInt($v, $ptr);
    } catch (e) {
        malformed($what, $ptr + " is out of range");
    }
    if ($n < 0) {
        malformed($what, $ptr + " is negative");
    }
    return $n;
}

# flag reads an optional bool: false when absent or null.
func flag(v as json.Value, ptr as string, what as string) {
    def t as string init json.typeOf($v, $ptr);
    if ($t == "missing" or $t == "null") {
        return false;
    }
    if ($t != "bool") {
        malformed($what, $ptr + " is not a boolean");
    }
    return json.asBool($v, $ptr);
}

# texts reads an optional list of strings: [] when absent or null.
func texts(v as json.Value, ptr as string, what as string) {
    def t as string init json.typeOf($v, $ptr);
    if ($t == "missing" or $t == "null") {
        return [];
    }
    if ($t != "list") {
        malformed($what, $ptr + " is not a list");
    }
    def out as list of string init [];
    for (def k in 0..json.length($v, $ptr)) {
        $out[] = required($v, $ptr + "/" + convert.toString($k), $what);
    }
    return $out;
}

# nodes reads an optional list of objects: [] when absent or null.
func nodes(v as json.Value, ptr as string, what as string) {
    def t as string init json.typeOf($v, $ptr);
    if ($t == "missing" or $t == "null") {
        return [];
    }
    if ($t != "list") {
        malformed($what, $ptr + " is not a list");
    }
    def out as list of json.Value init [];
    for (def k in 0..json.length($v, $ptr)) {
        def item as json.Value init json.get($v, $ptr + "/" + convert.toString($k));
        if (json.typeOf($item) != "map") {
            malformed($what, $ptr + "/" + convert.toString($k) + " is not an object");
        }
        $out[] = $item;
    }
    return $out;
}

# object reads an object that must be there.
func object(v as json.Value, ptr as string, what as string) {
    if (json.typeOf($v, $ptr) != "map") {
        if ($ptr == "") {
            malformed($what, "the reply is not a JSON object");
        }
        malformed($what, $ptr + " is not an object");
    }
    return json.get($v, $ptr);
}

# --- paging ----------------------------------------------------------------------

# pageFrom reads the paging object at `ptr` of a reply: `items` (JSON null
# items, which a search for playlists can hold, left out), `next` (null or
# a URL under the API base, where the token may go) and `total`.
func pageFrom(c as Client, v as json.Value, ptr as string, what as string) {
    def p as json.Value init object($v, $ptr, $what);
    if (json.typeOf($p, "/items") != "list") {
        malformed($what, $ptr + "/items is not a list");
    }
    def items as list of json.Value init [];
    for (def k in 0..json.length($p, "/items")) {
        def item as json.Value init json.get($p, "/items/" + convert.toString($k));
        if (json.typeOf($item) == "null") {
            continue;
        }
        if (json.typeOf($item) != "map") {
            malformed($what, $ptr + "/items/" + convert.toString($k) + " is not an object");
        }
        $items[] = $item;
    }
    def next as string init text($p, "/next", $what);
    if ($next != "" and (not strings.startsWith($next, $c.apiUrl + "/") or not urlOk($next))) {
        malformed($what, "the next page is not under the API URL: " + shown($next));
    }
    return Page{
        items: $items,
        size: json.length($p, "/items"),
        next: $next,
        total: number($p, "/total", $what)
    };
}

# tooMany throws the "limit" of a listing with more items than the client
# collects.
func tooMany(what as string, most as int) {
    throw Error{
        kind: "limit",
        message: "spotify: " + $what + ": more than " + convert.toString($most) + " items"
    };
}

# checkMost refuses a negative item count.
func checkMost(most as int) {
    if ($most < 0) {
        bad("most is 0 (all) or more, got " + convert.toString($most));
    }
}

# pageSize is the `limit` of each page request: the endpoint's largest
# unless fewer items are wanted.
func pageSize(most as int, largest as int) {
    if ($most > 0 and $most < $largest) {
        return $most;
    }
    return $largest;
}

# collect follows a listing's next links from `route` and returns its items,
# read from the paging object at `ptr` of each reply. `most` > 0 stops after
# that many items; 0 collects them all, up to the client's `maxItems`, and a
# listing with more is kind "limit". So is one past `MAX_PAGES` pages; a page
# with no items but a next link is a malformed reply.
func collect(c as Client, route as string, ptr as string, most as int) {
    checkMost($most);
    def cap as int init $most;
    if ($cap == 0) {
        $cap = setting($c.options.maxItems, MAX_ITEMS);
    }
    def what as string init said("GET", $route);
    def url as string init apiUrl($c, $route);
    def out as list of json.Value init [];
    def pages as int init 0;
    while ($url != "") {
        $pages = $pages + 1;
        if ($pages > MAX_PAGES) {
            throw Error{
                kind: "limit",
                message: "spotify: " + $what + ": more than " + convert.toString(MAX_PAGES) +
                    " pages"
            };
        }
        def page as string init said("GET", routeOf($c, $url));
        def p as Page init pageFrom($c, exchange($c, "GET", $url, "", $page), $ptr, $page);
        if ($p.size == 0 and $p.next != "") {
            malformed($page, "a page without items has a next page");
        }
        for (def item in $p.items) {
            if (len($out) == $cap) {
                if ($most > 0) {
                    return $out;
                }
                tooMany($what, $cap);
            }
            $out[] = $item;
        }
        if (len($out) == $cap and $p.next != "") {
            if ($most > 0) {
                return $out;
            }
            tooMany($what, $cap);
        }
        $url = $p.next;
    }
    return $out;
}

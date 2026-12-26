# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

# spotify - the fake Web API and accounts service the tests run against: an
# `httpd` server on a loopback port, in a spawned task, that answers canned
# replies in order and hands back every request it received. Spliced into
# spotify_test.j via include.

/** A canned reply. */
def struct Canned {
    status as int,
    headers as map of string to string,
    body as string
};

/** One request as the fake saw it. */
def struct Seen {
    method as string,
    path as string,
    query as string,
    auth as string,
    contentType as string,
    body as string
};

/** A running fake. */
def struct Fake {
    srv as httpd.Server,
    url as string,
    t as task of list of Seen
};

/**
 * Answer one request per reply, in order. The body of a reply with the
 * header `X-Fake-Latin1` is sent in ISO 8859-1.
 *
 * @param srv {httpd.Server} the listening server
 * @param replies {list of Canned} the replies
 * @return {list of Seen} the requests
 */
func serve(srv as httpd.Server, replies as list of Canned) {
    def seen as list of Seen init [];
    for (def r in $replies) {
        def req as httpd.Request init httpd.accept($srv);
        $seen[] = Seen{
            method: httpd.method($req),
            path: httpd.path($req),
            query: httpd.rawQuery($req),
            auth: httpd.header($req, "Authorization"),
            contentType: httpd.header($req, "Content-Type"),
            body: encoding.decode("utf-8", httpd.body($req))
        };
        for (def name in $r.headers) {
            httpd.setHeader($req, $name, $r.headers[$name]);
        }
        if (maps.has($r.headers, "X-Fake-Latin1")) {
            httpd.respond($req, $r.status, encoding.encode("iso-8859-1", $r.body));
        } else {
            httpd.respond($req, $r.status, $r.body);
        }
    }
    return $seen;
}

/**
 * Answer the accounts service and the Web API by path, as a service that
 * rotates refresh tokens does: the first refresh with `rt-1` gets `at-2` and
 * `rt-2`; `rt-1` is spent then, and a refresh that sends it again is refused
 * with `invalid_grant`. Every Web API request gets `USER`. It stops after
 * `answers` replies that end a call: a Web API reply or a refused refresh.
 *
 * @param srv {httpd.Server} the listening server
 * @param answers {int} how many calls to answer
 * @return {list of Seen} the requests
 */
func serveRotating(srv as httpd.Server, answers as int) {
    def seen as list of Seen init [];
    def spent as bool init false;
    def done as int init 0;
    while ($done < $answers) {
        def req as httpd.Request init httpd.accept($srv);
        def s as Seen init Seen{
            method: httpd.method($req),
            path: httpd.path($req),
            query: httpd.rawQuery($req),
            auth: httpd.header($req, "Authorization"),
            contentType: httpd.header($req, "Content-Type"),
            body: encoding.decode("utf-8", httpd.body($req))
        };
        $seen[] = $s;
        httpd.setHeader($req, "Content-Type", "application/json");
        if ($s.path == "/api/token") {
            if (not $spent and strings.contains($s.body, "refresh_token=rt-1")) {
                $spent = true;
                httpd.respond($req, 200, tokenReply("at-2", "rt-2").body);
            } else {
                httpd.respond(
                    $req,
                    400,
                    '{"error":"invalid_grant","error_description":"Invalid refresh token"}');
                $done = $done + 1;
            }
        } else {
            httpd.respond($req, 200, USER);
            $done = $done + 1;
        }
    }
    return $seen;
}

/**
 * A listening server not yet answering: for replies that carry its own URL.
 *
 * @return {httpd.Server} the server
 */
func listening() {
    return httpd.listen("127.0.0.1:0");
}

/**
 * Start answering on a listening server.
 *
 * @param srv {httpd.Server} the server
 * @param replies {list of Canned} the replies
 * @return {Fake} the fake
 */
func serveOn(srv as httpd.Server, replies as list of Canned) {
    def t as task of list of Seen init spawn {
        return serve($srv, $replies);
    };
    return Fake{srv: $srv, url: "http://" + httpd.address($srv), t: $t};
}

/**
 * Start a fake.
 *
 * @param replies {list of Canned} the replies
 * @return {Fake} the fake
 */
func fake(replies as list of Canned) {
    return serveOn(listening(), $replies);
}

# How long `finish` waits for the fake to be asked for every reply. A client
# that stops early (a 401 not followed by a renewal and a retry) would
# otherwise leave the test waiting on a request that never comes.
def const FAKE_WAIT_MS as int init 10000;

/**
 * Stop a fake once it has answered every reply, failing the test when the
 * client has not asked for all of them within `FAKE_WAIT_MS`.
 *
 * @param f {Fake} the fake
 * @return {list of Seen} what it received
 */
func finish(f as Fake) {
    try {
        def seen as list of Seen init task.waitTimeout($f.t, FAKE_WAIT_MS);
        httpd.shutdown($f.srv);
        return $seen;
    } catch (e) {
        if ($e.kind != "timeout") {
            throw $e;
        }
        abandon($f);
        throw Error{
            kind: "test",
            message: "the fake was not asked for every reply within " +
                convert.toString(FAKE_WAIT_MS) + " ms",
            file: "",
            line: 0,
            col: 0
        };
    }
}

/**
 * Stop a fake that may not have been asked for every reply.
 *
 * @param f {Fake} the fake
 */
func abandon(f as Fake) {
    httpd.shutdown($f.srv);
    task.cancel($f.t);
    task.discard($f.t);
}

/**
 * A JSON reply.
 *
 * @param status {int} the status
 * @param body {string} the JSON
 * @return {Canned} the reply
 */
func reply(status as int, body as string) {
    return Canned{status: $status, headers: {"Content-Type": "application/json"}, body: $body};
}

/**
 * A 200 JSON reply.
 *
 * @param body {string} the JSON
 * @return {Canned} the reply
 */
func ok(body as string) {
    return reply(200, $body);
}

/**
 * A 204 reply, as the player commands answer.
 *
 * @return {Canned} the reply
 */
func noContent() {
    return Canned{status: 204, headers: {}, body: ""};
}

/**
 * A Web API refusal in Spotify's regular error shape.
 *
 * @param status {int} the status
 * @param message {string} `error.message`
 * @return {Canned} the reply
 */
func refusal(status as int, message as string) {
    return reply(
        $status,
        '{"error":{"status":' + convert.toString($status) + ',"message":"' +
            $message + '"}}');
}

/**
 * A 429 with a Retry-After.
 *
 * @param seconds {string} the Retry-After value
 * @return {Canned} the reply
 */
func throttled(seconds as string) {
    return Canned{
        status: 429,
        headers: {"Content-Type": "application/json", "Retry-After": $seconds},
        body: '{"error":{"status":429,"message":"API rate limit exceeded"}}'
    };
}

/**
 * A token reply from the accounts service.
 *
 * @param access {string} the access token
 * @param refresh {string} the refresh token; "" to send none
 * @return {Canned} the reply
 */
func tokenReply(access as string, refresh as string) {
    def r as string init '';
    if ($refresh != "") {
        $r = ',"refresh_token":"' + $refresh + '"';
    }
    return ok('{"access_token":"' + $access + '","token_type":"Bearer",' +
        '"scope":"user-read-private","expires_in":3600' + $r + '}');
}

def const CID as string init "0123456789abcdef0123456789abcdef";

/**
 * User settings pointing at a fake.
 *
 * @param f {Fake} the fake
 * @return {oauth.Config} the settings
 */
func cfgOf(f as Fake) {
    return configAt($f.url, CID, "", ["user-read-playback-state", "user-library-read"]);
}

/**
 * A user token.
 *
 * @param access {string} the access token
 * @param expiresAt {int} its expiry, Unix seconds
 * @return {oauth.Token} the token
 */
func tok(access as string, expiresAt as int) {
    return oauth.Token{
        accessToken: $access,
        tokenType: "Bearer",
        refreshToken: "rt-1",
        scope: "user-read-private",
        expiresAt: $expiresAt,
        idToken: "",
        extra: {}
    };
}

/**
 * Settings that make retries quick.
 *
 * @return {Options} the settings
 */
func quick() {
    def o as Options;
    $o.backoffMs = 1;
    return $o;
}

/**
 * A user client for a fake with a valid token.
 *
 * @param f {Fake} the fake
 * @return {Client} the client
 */
func authed(f as Fake) {
    return authedWith($f, quick());
}

/**
 * A user client for a fake with a valid token and settings, the API URL
 * pointed at the fake.
 *
 * @param f {Fake} the fake
 * @param o {Options} the settings
 * @return {Client} the client
 */
func authedWith(f as Fake, o as Options) {
    def later as int init time.unix(time.now()) + 3600;
    def withUrl as Options init $o;
    $withUrl.apiUrl = $f.url + "/v1";
    return userClient(cfgOf($f), tok("at-1", $later), $withUrl);
}

/**
 * Settings for a fake: its API URL, quick retries.
 *
 * @param f {Fake} the fake
 * @return {Options} the settings
 */
func at(f as Fake) {
    def o as Options init quick();
    $o.apiUrl = $f.url + "/v1";
    return $o;
}

/**
 * A parsed query.
 *
 * @param s {Seen} the request
 * @return {map of string to string} its parameters
 */
func paramsOf(s as Seen) {
    return uri.parseQuery($s.query);
}

/**
 * Mark a call that should have thrown. The error reaches the test's own
 * `catch`, whose assertions on kind and reason then fail.
 */
func missed() {
    throw Error{kind: "missed", message: "the call did not fail"};
}

/**
 * The deck's error, its kind checked.
 *
 * @param e {SpotifyError} the error
 * @return {SpotifyError} the error
 */
func spOf(e as SpotifyError) {
    testing.assertEqual($e.kind, ERROR_KIND);
    return $e;
}

/**
 * Assert a call failed with the deck's input reason.
 *
 * @param e {SpotifyError} the error
 */
func isInput(e as SpotifyError) {
    testing.assertEqual(spOf($e).reason, "input");
}

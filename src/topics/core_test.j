# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

# spotify - white-box tests for the core topic, and the fixtures every
# topic's tests share. Spliced into spotify_test.j via include.

include "fixtures/fake_test.j";
include "fixtures/docs_test.j";

# --- settings ----------------------------------------------------------------------

# clientAt is a user client on the API base URL `url`, for the settings tests.
func clientAt(url as string) {
    def later as int init time.unix(time.now()) + 3600;
    return userClient(
        configAt("https://accounts.example.org", CID, "", []),
        tok("at-1", $later),
        Options{apiUrl: $url});
}

func testApiUrlIsHttpsOrLoopback() {
    testing.assertEqual(
        clientAt("https://api.example.org/v1/").apiUrl,
        "https://api.example.org/v1");
    testing.assertEqual(clientAt("http://127.0.0.1:9/v1").apiUrl, "http://127.0.0.1:9/v1");
    # "" and the omitted options are the default
    testing.assertEqual(clientAt("").apiUrl, API_URL);
    def later as int init time.unix(time.now()) + 3600;
    testing.assertEqual(
        userClient(cfgOfUrl("https://accounts.example.org"), tok("at-1", $later)).apiUrl,
        API_URL);
    for (def badUrl in [
        "http://api.example.org/v1",
        "https://user@api.example.org/v1",
        "https://api.example.org/v1?x=1",
        "https://api.example.org/v1#f",
        "ftp://api.example.org",
        " "
    ]) {
        try {
            clientAt($badUrl);
            missed();
        } catch (e) {
            isInput($e);
        }
    }
}

# cfgOfUrl is user settings on an accounts service URL.
func cfgOfUrl(url as string) {
    return configAt($url, CID, "", []);
}

func testUrlErrorsHideThePassword() {
    def seen as list of string init [];
    for (def bad in [
        "https://admin:s3cret@api.example.org/v1",
        "http://a:s3/cr@et@api.example.org"
    ]) {
        def o as Options init quick();
        $o.apiUrl = $bad;
        try {
            checkedOptions($o);
        } catch (e) {
            $seen[] = $e.message;
        }
        try {
            def c as Client;
            $c.apiUrl = $bad;
            apiUrl($c, "/me");
        } catch (e) {
            $seen[] = $e.message;
        }
        try {
            configAt($bad, CID, "", []);
        } catch (e) {
            $seen[] = $e.message;
        }
        try {
            def cfg as oauth.Config;
            authorize($cfg, "http://u:s3cret@api.example.org/callback");
        } catch (e) {
            $seen[] = $e.message;
        }
    }
    testing.assertEqual(len($seen), 8);
    for (def m in $seen) {
        testing.assertContains($m, "***@api.example.org");
        testing.assertFalse(strings.contains($m, "s3"));
    }
}

func testOptionsDefaults() {
    def o as Options;
    testing.assertEqual($o.apiUrl, API_URL);
    testing.assertEqual($o.timeoutMs, TIMEOUT_MS);
    testing.assertEqual($o.requestTimeoutMs, REQUEST_TIMEOUT_MS);
    testing.assertEqual($o.replyLimit, REPLY_LIMIT);
    testing.assertEqual($o.maxItems, MAX_ITEMS);
    testing.assertEqual($o.maxAttempts, MAX_ATTEMPTS);
    testing.assertEqual($o.maxWaitMs, MAX_WAIT_MS);
    testing.assertEqual($o.backoffMs, BACKOFF_MS);
    testing.assertEqual(Options{market: "AT"}.timeoutMs, TIMEOUT_MS);
    # a cap of 0 is still its default
    def zero as Options;
    $zero.backoffMs = 0;
    testing.assertEqual(
        backoffMs(
            Client{
                apiUrl: API_URL,
                config: cfgOfUrl("https://accounts.example.org"),
                appOnly: false,
                tokens: kv.open(),
                tokenFile: "",
                market: "",
                options: $zero
            },
            1),
        BACKOFF_MS);
}

func testOptionsRefuseNegatives() {
    def f as Fake init fake([]);
    def o as Options;
    $o.maxWaitMs = -1;
    try {
        authedWith($f, $o);
        missed();
    } catch (e) {
        isInput($e);
        testing.assertContains($e.message, "maxWaitMs");
    }
    finish($f);
}

func testOptionsRefuseADeadlineOutOfRange() {
    def f as Fake init fake([]);
    def o as Options;
    $o.requestTimeoutMs = 9223372036855;
    try {
        authedWith($f, $o);
        missed();
    } catch (e) {
        isInput($e);
        testing.assertContains($e.message, "requestTimeoutMs");
    }
    # a client's options changed by hand are checked before the write is sent
    def c as Client init authed($f);
    $c.options.requestTimeoutMs = 9223372036855;
    try {
        skipToNext($c, "");
        missed();
    } catch (e) {
        isInput($e);
    }
    testing.assertEqual(len(finish($f)), 0);
    for (def ms in [9223372036854, math.MAX_INT]) {
        def g as Fake init fake([ok(USER)]);
        def wide as Options init quick();
        $wide.requestTimeoutMs = $ms;
        me(authedWith($g, $wide));
        finish($g);
    }
}

func testMarket() {
    def later as int init time.unix(time.now()) + 3600;
    def cfg as oauth.Config init cfgOfUrl("https://accounts.example.org");
    for (def m in ["AT", "from_token", ""]) {
        testing.assertEqual(userClient($cfg, tok("at-1", $later), Options{market: $m}).market, $m);
    }
    for (def m in ["at", "AUT", "A", "from-token"]) {
        try {
            userClient($cfg, tok("at-1", $later), Options{market: $m});
            missed();
        } catch (e) {
            isInput($e);
        }
    }
    # a copy's market changed by hand is checked when it is sent
    def f as Fake init fake([]);
    def c as Client init authed($f);
    $c.market = "at";
    try {
        track($c, "11dFghVXANMlKmJXsNCbNl");
        missed();
    } catch (e) {
        isInput($e);
    }
    finish($f);
}

# --- errors --------------------------------------------------------------------------

func testReasonByStatus() {
    testing.assertEqual(reasonOf(400, "", false), "bad-request");
    testing.assertEqual(reasonOf(401, "", false), "auth");
    testing.assertEqual(reasonOf(403, "", false), "forbidden");
    testing.assertEqual(reasonOf(404, "", false), "not-found");
    testing.assertEqual(reasonOf(429, "", false), "rate-limited");
    testing.assertEqual(reasonOf(429, "QUOTA_EXCEEDED", false), "quota");
    testing.assertEqual(reasonOf(500, "", false), "refused");
    testing.assertEqual(reasonOf(403, "", true), "premium");
    testing.assertEqual(reasonOf(404, "", true), "no-device");
    # the reason string does not decide a player error
    testing.assertEqual(reasonOf(403, "PREMIUM_REQUIRED", false), "forbidden");
    testing.assertEqual(reasonOf(400, "NO_ACTIVE_DEVICE", true), "bad-request");
}

func testPlayerRoutes() {
    testing.assertTrue(isPlayer("/me/player"));
    testing.assertTrue(isPlayer("/me/player?market=AT"));
    testing.assertTrue(isPlayer("/me/player/play?device_id=x"));
    testing.assertFalse(isPlayer("/me/players"));
    testing.assertFalse(isPlayer("/me/playlists"));
}

func testApiErrorShapes() {
    def a as map of string to string init apiError(
        '{"error":{"status":403,"message":"Player command failed: Premium required",' +
            '"reason":"PREMIUM_REQUIRED"}}');
    testing.assertEqual($a["message"], "Player command failed: Premium required");
    testing.assertEqual($a["reason"], "PREMIUM_REQUIRED");
    $a = apiError('{"error":"invalid_client","error_description":"Invalid client secret"}');
    testing.assertEqual($a["message"], "invalid_client: Invalid client secret");
    $a = apiError("<html>bad gateway</html>");
    testing.assertEqual($a["message"], "");
}

func testRefusalCarriesSpotifyFields() {
    def f as Fake init fake([refusal(404, "Non existing id: 11dFghVXANMlKmJXsNCbNl")]);
    try {
        track(authed($f), "11dFghVXANMlKmJXsNCbNl");
        missed();
    } catch (e) {
        def x as SpotifyError init spOf($e);
        testing.assertEqual($x.status, 404);
        testing.assertEqual($x.reason, "not-found");
        testing.assertEqual($x.detail, "Non existing id: 11dFghVXANMlKmJXsNCbNl");
        testing.assertEqual(
            $x.message,
            "spotify: GET /tracks/11dFghVXANMlKmJXsNCbNl: HTTP 404: " +
                "Non existing id: 11dFghVXANMlKmJXsNCbNl");
    }
    finish($f);
}

func testForbiddenOutsideThePlayer() {
    def f as Fake init fake([refusal(403, "User not registered in the Developer Dashboard")]);
    try {
        me(authed($f));
        missed();
    } catch (e) {
        testing.assertEqual(spOf($e).reason, "forbidden");
        testing.assertEqual($e.status, 403);
    }
    finish($f);
}

func testDetailIsCleanedAndRedacted() {
    def long as string init "";
    for (def i in 0..500) {
        $long = $long + "xxxxxxxxxx";
    }
    def f as Fake init fake([
        refusal(
            400,
            "bad header Bearer at-1 and at-1 again, secret s3cretvalue, " +
                "Basic dXNlcjpwdw== " + '\u001b]0;title\u0007 \u001b[31mred' + $long)
    ]);
    def c as Client init authed($f);
    $c.config.clientSecret = "s3cretvalue";
    try {
        me($c);
        missed();
    } catch (e) {
        def se as SpotifyError init spOf($e);
        testing.assertEqual($se.reason, "bad-request");
        for (def leak in ["at-1", "s3cretvalue", "dXNlcjpwdw", "\u001b", "\u0007"]) {
            testing.assertFalse(strings.contains($se.detail, $leak));
            testing.assertFalse(strings.contains($se.message, $leak));
        }
        testing.assertContains($se.detail, "Bearer [redacted]");
        testing.assertContains($se.detail, "Basic [redacted]");
        testing.assertTrue(len($se.detail) <= REASON_SHOWN + 3);
        testing.assertTrue(strings.endsWith($se.detail, "..."));
        testing.assertFalse(regex.matches('[^\x20-\x7e]', $se.detail));
        testing.assertContains($se.message, $se.detail);
    }
    finish($f);
}

func testMessagesAreCleaned() {
    testing.assertEqual(plain("a\u001b[31mb", 80), "a?[31mb");
    testing.assertEqual(plain("abcdef", 3), "abc...");
}

# --- tokens and renewal -----------------------------------------------------------------

func testBearerIsSent() {
    def f as Fake init fake([ok(USER)]);
    me(authed($f));
    def seen as list of Seen init finish($f);
    testing.assertEqual($seen[0].auth, "Bearer at-1");
    testing.assertEqual($seen[0].path, "/v1/me");
}

func testExpiredTokenIsRefreshedFirst() {
    def f as Fake init fake([tokenReply("at-2", ""), ok(USER)]);
    def c as Client init userClient(cfgOf($f), tok("at-1", 1), at($f));
    me($c);
    def seen as list of Seen init finish($f);
    testing.assertEqual($seen[0].path, "/api/token");
    def form as map of string to string init uri.parseQuery($seen[0].body);
    testing.assertEqual($form["grant_type"], "refresh_token");
    testing.assertEqual($form["refresh_token"], "rt-1");
    testing.assertEqual($form["client_id"], CID);
    testing.assertFalse(maps.has($form, "client_secret"));
    testing.assertEqual($seen[1].auth, "Bearer at-2");
    # no refresh token in the reply: the old one is kept
    testing.assertEqual(token($c).refreshToken, "rt-1");
}

func testUnauthorizedRenewsOnceAndRetries() {
    def f as Fake init fake([
        refusal(401, "The access token expired"),
        tokenReply("at-2", "rt-2"),
        ok(USER)
    ]);
    def c as Client init authed($f);
    testing.assertEqual(me($c).id, "wizzler");
    def seen as list of Seen init finish($f);
    testing.assertEqual(len($seen), 3);
    testing.assertEqual($seen[0].auth, "Bearer at-1");
    testing.assertEqual($seen[2].auth, "Bearer at-2");
    testing.assertEqual(token($c).accessToken, "at-2");
}

func testRefreshTokenRotates() {
    # the first refresh hands out rt-2; the next one must send rt-2, not rt-1
    def f as Fake init fake([
        refusal(401, "The access token expired"),
        tokenReply("at-2", "rt-2"),
        ok(USER),
        refusal(401, "The access token expired"),
        tokenReply("at-3", "rt-3"),
        ok(USER)
    ]);
    def c as Client init authed($f);
    me($c);
    testing.assertEqual(token($c).refreshToken, "rt-2");
    me($c);
    def seen as list of Seen init finish($f);
    testing.assertContains($seen[1].body, "refresh_token=rt-1");
    testing.assertContains($seen[4].body, "refresh_token=rt-2");
    testing.assertEqual(token($c).refreshToken, "rt-3");
}

func testConcurrentRenewalRefreshesOnce() {
    # two tasks share a client whose token has expired: one refresh, whose
    # token both use (a second refresh would resend the rotated rt-1)
    def srv as httpd.Server init listening();
    def t as task of list of Seen init spawn {
        return serveRotating($srv, 2);
    };
    def f as Fake init Fake{srv: $srv, url: "http://" + httpd.address($srv), t: $t};
    def c as Client init userClient(cfgOf($f), tok("at-1", 1), at($f));
    def a as task of string init spawn {
        return me($c).id;
    };
    def b as task of string init spawn {
        return me($c).id;
    };
    def failures as list of string init [];
    for (def w in [$a, $b]) {
        try {
            testing.assertEqual(task.waitTimeout($w, FAKE_WAIT_MS), "wizzler");
        } catch (e) {
            $failures[] = $e.kind + ": " + $e.message;
        }
    }
    def seen as list of Seen init finish($f);
    testing.assertEqual($failures, []);
    def refreshes as int init 0;
    for (def s in $seen) {
        if ($s.path == "/api/token") {
            $refreshes = $refreshes + 1;
        } else {
            testing.assertEqual($s.auth, "Bearer at-2");
        }
    }
    testing.assertEqual($refreshes, 1);
    testing.assertEqual(token($c).refreshToken, "rt-2");
}

func testRenewalOfAStaleTokenUsesTheNewerOne() {
    # the task that waited for another's renewal finds the token it read
    # replaced, and uses the new one instead of refreshing again
    def f as Fake init fake([tokenReply("at-2", "rt-2"), ok(USER)]);
    def c as Client init authed($f);
    def stale as string init kv.get($c.tokens, TOKEN_KEY);
    def first as string init renewed($c, $stale);
    testing.assertEqual(renewed($c, $stale), $first);
    me($c);
    def seen as list of Seen init finish($f);
    testing.assertEqual($seen[0].path, "/api/token");
    testing.assertEqual($seen[1].auth, "Bearer at-2");
}

func testCopiesShareTheRenewedToken() {
    def f as Fake init fake([
        refusal(401, "expired"),
        tokenReply("at-2", "rt-2"),
        ok(USER),
        ok(USER)
    ]);
    def a as Client init authed($f);
    def b as Client init $a;
    $b.market = "AT";
    me($a);
    me($b);
    def seen as list of Seen init finish($f);
    testing.assertEqual($seen[3].auth, "Bearer at-2");
}

func testSecondUnauthorizedIsAnError() {
    def f as Fake init fake([
        refusal(401, "Invalid access token"),
        tokenReply("at-2", ""),
        refusal(401, "Invalid access token")
    ]);
    try {
        me(authed($f));
        missed();
    } catch (e) {
        testing.assertEqual(spOf($e).reason, "auth");
        testing.assertEqual($e.status, 401);
    }
    testing.assertEqual(len(finish($f)), 3);
}

func testNoRefreshTokenMeansSignInAgain() {
    def f as Fake init fake([]);
    def t as oauth.Token init tok("at-1", 1);
    $t.refreshToken = "";
    def c as Client init userClient(cfgOf($f), $t, at($f));
    try {
        me($c);
        missed();
    } catch (e) {
        testing.assertEqual(spOf($e).reason, "auth");
        testing.assertContains($e.message, "sign in again");
    }
    finish($f);
}

func testRenewedTokenIsSavedToTheFile() {
    def dir as string init fs.makeTempDir(os.tempDir(), "spotify-test-");
    def path as string init $dir + "/token.json";
    def f as Fake init fake([refusal(401, "expired"), tokenReply("at-2", "rt-2"), ok(USER)]);
    me(authedWith($f, Options{tokenFile: $path}));
    finish($f);
    def saved as oauth.Token init oauth.load($path);
    testing.assertEqual($saved.refreshToken, "rt-2");
    def again as Client init fromTokenFile(cfgOf($f), $path);
    testing.assertEqual(token($again).accessToken, "at-2");
    testing.assertEqual($again.tokenFile, $path);
    fs.removeAll($dir);
}

func testAFailedSaveNamesTheFileAndKeepsTheToken() {
    def dir as string init fs.makeTempDir(os.tempDir(), "spotify-test-");
    def path as string init $dir + "/gone/token.json";
    def f as Fake init fake([refusal(401, "expired"), tokenReply("at-2", "rt-2"), ok(USER)]);
    def c as Client init authedWith($f, Options{tokenFile: $path});
    try {
        me($c);
        missed();
    } catch (e) {
        testing.assertEqual(spOf($e).reason, "token-file");
        testing.assertContains($e.message, $path);
        testing.assertFalse(strings.contains($e.message, "at-2"));
        testing.assertFalse(strings.contains($e.message, "rt-2"));
    }
    # the rotated token is in the store, and the next call uses it
    testing.assertEqual(token($c).refreshToken, "rt-2");
    me($c);
    testing.assertEqual(finish($f)[2].auth, "Bearer at-2");
    fs.removeAll($dir);
}

func testTokenWithoutAccessTokenIsRefused() {
    def f as Fake init fake([]);
    try {
        userClient(cfgOf($f), tok("", 0));
        missed();
    } catch (e) {
        isInput($e);
    }
    def t as oauth.Token init tok("at", 0);
    $t.tokenType = "mac";
    try {
        userClient(cfgOf($f), $t);
        missed();
    } catch (e) {
        isInput($e);
    }
    finish($f);
}

# --- rate limits and retries ---------------------------------------------------------------

func testRateLimitHonoursRetryAfter() {
    def f as Fake init fake([throttled("1"), ok(USER)]);
    def started as int init nowMs();
    me(authed($f));
    testing.assertTrue(nowMs() - $started >= 1000);
    testing.assertEqual(len(finish($f)), 2);
}

func testRateLimitWithoutRetryAfterBacksOff() {
    def f as Fake init fake([
        reply(429, '{"error":{"status":429,"message":"API rate limit exceeded"}}'),
        reply(429, '{"error":{"status":429,"message":"API rate limit exceeded"}}'),
        ok(USER)
    ]);
    me(authed($f));
    testing.assertEqual(len(finish($f)), 3);
}

func testRateLimitPastTheWaitBudgetIsATimeout() {
    def f as Fake init fake([throttled("120")]);
    def o as Options init quick();
    $o.maxWaitMs = 5000;
    def started as int init nowMs();
    try {
        me(authedWith($f, $o));
        missed();
    } catch (e) {
        testing.assertEqual($e.kind, "timeout");
        testing.assertContains($e.message, "wait budget");
    }
    # it gave up at once instead of sleeping
    testing.assertTrue(nowMs() - $started < 5000);
    testing.assertEqual(len(finish($f)), 1);
}

# The longest waits are read too: a wait past the budget ends the call, and
# is reported.
func testLongRetryAfterIsNotIgnored() {
    for (def seconds in ["100000000", "99999999999999999999"]) {
        def f as Fake init fake([throttled($seconds)]);
        try {
            skipToNext(authed($f), "");
            missed();
        } catch (e) {
            testing.assertEqual($e.kind, "timeout");
        }
        testing.assertEqual(len(finish($f)), 1);
    }
    testing.assertEqual(retryAfterMs({"retry-after": " 100000000 "}), 100000000000);
    testing.assertEqual(retryAfterMs({"retry-after": "0000000000000000007"}), 7000);
    testing.assertEqual(retryAfterMs({"retry-after": "0"}), 0);
    testing.assertEqual(
        retryAfterMs({"retry-after": "99999999999999999999"}),
        MAX_RETRY_AFTER_S * 1000);
    testing.assertEqual(retryAfterMs({}), 0);
}

# A wait the deck cannot read is not replaced by a shorter one.
func testAnUnreadRetryAfterStopsTheRetry() {
    for (def value in ["Wed, 21 Oct 2026 07:28:00 GMT", "-1", "1.5", "soon"]) {
        def f as Fake init fake([throttled($value)]);
        try {
            me(authed($f));
            missed();
        } catch (e) {
            testing.assertEqual(spOf($e).reason, "rate-limited");
            testing.assertEqual($e.retryAfter, 0);
        }
        testing.assertEqual(len(finish($f)), 1);
    }
}

func testRateLimitAttemptsRunOut() {
    def o as Options init quick();
    $o.maxAttempts = 2;
    def f as Fake init fake([throttled("0"), throttled("0")]);
    try {
        me(authedWith($f, $o));
        missed();
    } catch (e) {
        testing.assertEqual(spOf($e).reason, "rate-limited");
        testing.assertEqual($e.status, 429);
    }
    testing.assertEqual(len(finish($f)), 2);
}

func testQuotaIsNotRetried() {
    def f as Fake init fake([
        Canned{
            status: 429,
            headers: {"Content-Type": "application/json", "Retry-After": "3600"},
            body: QUOTA
        }
    ]);
    try {
        me(authed($f));
        missed();
    } catch (e) {
        def x as SpotifyError init spOf($e);
        testing.assertEqual($x.reason, "quota");
        testing.assertEqual($x.apiReason, "QUOTA_EXCEEDED");
        testing.assertEqual($x.retryAfter, 3600000);
    }
    testing.assertEqual(len(finish($f)), 1);
}

func testGetIsRetriedOnServerErrors() {
    def f as Fake init fake([
        refusal(503, "Service unavailable"),
        refusal(502, "Bad gateway"),
        ok(USER)
    ]);
    me(authed($f));
    testing.assertEqual(len(finish($f)), 3);
}

func testRefusalsThatAreNotUtf8KeepTheirStatus() {
    def latin as map of string to string init {"X-Fake-Latin1": "1"};
    def f as Fake init fake([
        Canned{status: 503, headers: $latin, body: "überlastet"},
        ok(USER),
        Canned{status: 404, headers: $latin, body: "für"},
        Canned{status: 200, headers: $latin, body: "für"}
    ]);
    def c as Client init authed($f);
    # a 503 is retried whatever its body
    me($c);
    try {
        me($c);
        missed();
    } catch (e) {
        testing.assertEqual(spOf($e).reason, "not-found");
        testing.assertEqual($e.status, 404);
    }
    try {
        me($c);
        missed();
    } catch (e) {
        testing.assertEqual(spOf($e).reason, "reply");
        testing.assertContains($e.message, "the reply is not UTF-8");
    }
    testing.assertEqual(len(finish($f)), 4);
}

func testPostIsNotRetriedOnServerErrors() {
    def f as Fake init fake([refusal(503, "Service unavailable")]);
    try {
        skipToNext(authed($f), "");
        missed();
    } catch (e) {
        testing.assertEqual(spOf($e).reason, "refused");
        testing.assertEqual($e.status, 503);
    }
    testing.assertEqual(len(finish($f)), 1);
}

func testUnsentRequestIsRetriedThenPassedOn() {
    # a port nothing listens on: refused before anything is sent
    def srv as httpd.Server init httpd.listen("127.0.0.1:0");
    def url as string init "http://" + httpd.address($srv);
    httpd.shutdown($srv);
    def o as Options init quick();
    $o.maxAttempts = 3;
    $o.apiUrl = $url + "/v1";
    def later as int init time.unix(time.now()) + 3600;
    def c as Client init userClient(configAt($url, CID, "", []), tok("at-1", $later), $o);
    try {
        me($c);
        missed();
    } catch (e) {
        testing.assertEqual($e.kind, "net");
        testing.assertFalse($e.sent);
    }
}

func testBackoffDoubles() {
    def f as Fake init fake([]);
    def o as Options;
    $o.backoffMs = 100;
    def c as Client init authedWith($f, $o);
    testing.assertEqual(backoffMs($c, 1), 100);
    testing.assertEqual(backoffMs($c, 2), 200);
    testing.assertEqual(backoffMs($c, 3), 400);
    testing.assertEqual(backoffMs($c, 20), 30000);
    finish($f);
}

func testRequestDeadline() {
    # a server that accepts and never answers
    def srv as httpd.Server init httpd.listen("127.0.0.1:0");
    def url as string init "http://" + httpd.address($srv);
    def o as Options init quick();
    $o.requestTimeoutMs = 300;
    $o.maxAttempts = 1;
    $o.apiUrl = $url + "/v1";
    def later as int init time.unix(time.now()) + 3600;
    def c as Client init userClient(configAt($url, CID, "", []), tok("at-1", $later), $o);
    try {
        me($c);
        missed();
    } catch (e) {
        testing.assertEqual($e.kind, "timeout");
        testing.assertContains($e.message, "spotify: GET /me");
    }
    httpd.shutdown($srv);
}

func testReplyCap() {
    def f as Fake init fake([ok(USER)]);
    def o as Options init quick();
    $o.replyLimit = 16;
    try {
        me(authedWith($f, $o));
        missed();
    } catch (e) {
        testing.assertEqual($e.kind, "limit");
        testing.assertContains($e.message, "spotify: GET /me");
    }
    finish($f);
}

func testMalformedReply() {
    def f as Fake init fake([ok("not json")]);
    try {
        me(authed($f));
        missed();
    } catch (e) {
        testing.assertEqual(spOf($e).reason, "reply");
    }
    finish($f);
}

# --- call ------------------------------------------------------------------------------------

func testCall() {
    def f as Fake init fake([ok('{"items":[]}'), noContent()]);
    def c as Client init authed($f);
    def v as json.Value init call($c, "get", "/me/top/artists?limit=5", "");
    testing.assertEqual(json.typeOf($v, "/items"), "list");
    testing.assertEqual(json.typeOf(call($c, "PUT", "/me/player/repeat?state=off", '{}')), "null");
    def seen as list of Seen init finish($f);
    testing.assertEqual($seen[0].method, "GET");
    testing.assertEqual($seen[0].path, "/v1/me/top/artists");
    testing.assertEqual($seen[0].query, "limit=5");
    testing.assertEqual($seen[1].contentType, "application/json");
}

func testCallRefusesBadInput() {
    def f as Fake init fake([]);
    def c as Client init authed($f);
    for (def args in [
        ["PATCH", "/me", ""],
        ["GET", "me", ""],
        ["GET", "//evil.example/x", ""],
        ["GET", "/me x", ""],
        ["GET", "/me#x", ""],
        ["POST", "/me/playlists", '{not json']
    ]) {
        try {
            call($c, $args[0], $args[1], $args[2]);
            missed();
        } catch (e) {
            isInput($e);
        }
    }
    finish($f);
}

func testQueryEncoding() {
    testing.assertEqual(queryOf({}), "");
    testing.assertEqual(queryOf({"q": "a b&c", "ids": "x,y"}), "?q=a%20b%26c&ids=x,y");
}

# --- paging ---------------------------------------------------------------------------------

func testPagingFollowsNext() {
    def srv as httpd.Server init listening();
    def base as string init "http://" + httpd.address($srv);
    def next as string init $base + "/v1/me/tracks?offset=1&limit=1";
    def saved as string init '{"added_at":"2026-01-01T00:00:00Z","track":' + TRACK + '}';
    def f as Fake init serveOn($srv, [ok(paged([$saved], $next, 2)), ok(paged([$saved], "", 2))]);
    def got as list of SavedTrack init savedTracks(authed($f), 0);
    def seen as list of Seen init finish($f);
    testing.assertEqual(len($got), 2);
    testing.assertEqual($seen[0].query, "limit=50");
    testing.assertEqual($seen[1].path, "/v1/me/tracks");
    testing.assertEqual($seen[1].query, "offset=1&limit=1");
    testing.assertEqual($seen[1].auth, "Bearer at-1");
}

func testPagingStopsAtMost() {
    def srv as httpd.Server init listening();
    def base as string init "http://" + httpd.address($srv);
    def saved as string init '{"added_at":"2026-01-01T00:00:00Z","track":' + TRACK + '}';
    def f as Fake init serveOn(
        $srv,
        [ok(paged([$saved, $saved], $base + "/v1/me/tracks?offset=2", 9))]);
    def got as list of SavedTrack init savedTracks(authed($f), 2);
    def seen as list of Seen init finish($f);
    testing.assertEqual(len($got), 2);
    # one page only, and asked for no more than wanted
    testing.assertEqual(len($seen), 1);
    testing.assertEqual($seen[0].query, "limit=2");
}

func testPagingCapIsALimit() {
    def srv as httpd.Server init listening();
    def base as string init "http://" + httpd.address($srv);
    def saved as string init '{"added_at":"2026-01-01T00:00:00Z","track":' + TRACK + '}';
    def f as Fake init serveOn(
        $srv,
        [ok(paged([$saved, $saved], $base + "/v1/me/tracks?offset=2", 9))]);
    def o as Options init quick();
    $o.maxItems = 2;
    try {
        savedTracks(authedWith($f, $o), 0);
        missed();
    } catch (e) {
        testing.assertEqual($e.kind, "limit");
        testing.assertContains($e.message, "more than 2 items");
    }
    testing.assertEqual(len(finish($f)), 1);
}

func testPagingCapWithinOnePage() {
    def saved as string init '{"added_at":"2026-01-01T00:00:00Z","track":' + TRACK + '}';
    def f as Fake init fake([ok(paged([$saved, $saved, $saved], "", 3))]);
    def o as Options init quick();
    $o.maxItems = 2;
    try {
        savedTracks(authedWith($f, $o), 0);
        missed();
    } catch (e) {
        testing.assertEqual($e.kind, "limit");
    }
    finish($f);
}

func testForeignNextIsRefused() {
    def saved as string init '{"added_at":"2026-01-01T00:00:00Z","track":' + TRACK + '}';
    def f as Fake init fake([ok(paged([$saved], "https://evil.example/v1/me/tracks?offset=1", 2))]);
    try {
        savedTracks(authed($f), 0);
        missed();
    } catch (e) {
        testing.assertEqual(spOf($e).reason, "reply");
        testing.assertContains($e.message, "not under the API URL");
    }
    finish($f);
}

func testEmptyPageWithNextIsRefused() {
    def srv as httpd.Server init listening();
    def base as string init "http://" + httpd.address($srv);
    def f as Fake init serveOn($srv, [ok(paged([], $base + "/v1/me/tracks?offset=0", 5))]);
    try {
        savedTracks(authed($f), 0);
        missed();
    } catch (e) {
        testing.assertEqual(spOf($e).reason, "reply");
    }
    finish($f);
}

func testPageOfNullsIsNotTheEnd() {
    def srv as httpd.Server init listening();
    def base as string init "http://" + httpd.address($srv);
    def f as Fake init serveOn(
        $srv,
        [
            ok('{"playlists":' + paged(["null", "null"], $base + "/v1/search?offset=2", 3) + '}'),
            ok('{"playlists":' + paged([PLAYLIST], "", 3) + '}')
        ]);
    testing.assertEqual(len(searchPlaylists(authed($f), "jazz", 0)), 1);
    testing.assertEqual(len(finish($f)), 2);
}

func testIntegersOutsideInt64() {
    try {
        number(json.decode('{"n":9223372036854775808}'), "/n", "x");
        missed();
    } catch (e) {
        testing.assertEqual($e.kind, "spotify");
        testing.assertContains($e.message, "/n is out of range");
    }
}

func testPageSize() {
    testing.assertEqual(pageSize(0, 50), 50);
    testing.assertEqual(pageSize(7, 50), 7);
    testing.assertEqual(pageSize(80, 50), 50);
}

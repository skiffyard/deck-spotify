# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

# spotify - white-box tests for the auth topic. Spliced into spotify_test.j
# via include.

/**
 * The S256 PKCE challenge of a verifier (RFC 7636 section 4.2), computed
 * here to check what `oauth.authorize` puts in the URL.
 *
 * @param verifier {string} the code verifier
 * @return {string} base64url(SHA-256(verifier)) without padding
 */
func s256(verifier as string) {
    def digest as bytes init hash.compute("sha256", encoding.encode("utf-8", $verifier));
    return strings.replace(encoding.toText("base64-url", $digest), "=", "");
}

func testPkceVectorOfRfc7636() {
    # RFC 7636 appendix B
    testing.assertEqual(
        s256("dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"),
        "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM");
}

func testConfigs() {
    def app as oauth.Config init appConfig(CID, "secret");
    testing.assertEqual($app.tokenUrl, "https://accounts.spotify.com/api/token");
    testing.assertEqual($app.clientSecret, "secret");
    testing.assertEqual($app.scope, "");
    def user as oauth.Config init userConfig(
        CID,
        ["user-library-read", "user-top-read", "user-library-read"]);
    testing.assertEqual($user.authorizeUrl, "https://accounts.spotify.com/authorize");
    testing.assertEqual($user.clientSecret, "");
    testing.assertEqual($user.scope, "user-library-read user-top-read");
}

func testConfigsRefuseBadInput() {
    for (def args in [
        ["https://accounts.spotify.com", "ABC", "", "user-top-read"],
        ["https://accounts.spotify.com", CID, "a b", "user-top-read"],
        ["https://accounts.spotify.com", CID, "", "streaming"],
        ["https://accounts.spotify.com", CID, "", "user-read-everything"],
        ["http://accounts.example.org", CID, "", "user-top-read"]
    ]) {
        try {
            configAt($args[0], $args[1], $args[2], [$args[3]]);
            missed();
        } catch (e) {
            isInput($e);
        }
    }
    try {
        appConfig(CID, "");
        missed();
    } catch (e) {
        isInput($e);
    }
}

func testRedirectRules() {
    for (def good in [
        "https://example.org/callback",
        "https://example.org:8443/cb",
        "http://127.0.0.1:8000/callback",
        "http://[::1]:8000/callback",
        "com.example.app:/callback",
        "com.example.app://callback",
        "my-app-login://callback",
        "my-app-login://callback/done"
    ]) {
        testing.assertTrue(isValidRedirect($good));
    }
    for (def badUri in [
        "http://localhost:8000/callback",
        "http://127.0.0.1/callback",
        "http://example.org/callback",
        "https://example.org/cb#frag",
        "https://user@example.org/cb",
        "http://127.0.0.1:8000/a%20b",
        "https://exa mple.org/cb",
        "myapp:/callback",
        "my-app-login://",
        "my-app-login:///callback",
        "my-app-login://callback:80/x",
        "my-app-login://user@callback",
        "my-app-login://callback#frag",
        "my_app://callback",
        "javascript://callback",
        "file://callback/x",
        "http://127.0.0.1:0/callback",
        "http://127.0.0.1:65536/callback",
        "http://127.0.0.1:99999/callback",
        "https://example.org:0/cb",
        ""
    ]) {
        testing.assertFalse(isValidRedirect($badUri));
    }
}

func testAnAppSchemeSignsIn() {
    def cfg as oauth.Config init userConfig(CID, ["user-read-playback-state"]);
    def req as oauth.AuthRequest init authorize($cfg, "my-app-login://callback");
    def q as map of string to string init uri.parseQuery(strings.split($req.url, "?")[1]);
    testing.assertEqual($q["redirect_uri"], "my-app-login://callback");
    testing.assertEqual(
        oauth.codeFromRedirect($req, "my-app-login://callback?code=abc&state=" + $req.state),
        "abc");
    # the rest of the URL is as for any other redirect URI
    testing.assertEqual($q["state"], $req.state);
    testing.assertEqual($q["client_id"], CID);
    testing.assertEqual($q["response_type"], "code");
    testing.assertEqual($q["scope"], "user-read-playback-state");
    testing.assertEqual($q["code_challenge"], s256($req.verifier));
    testing.assertEqual($q["code_challenge_method"], "S256");
    testing.assertFalse(strings.contains($req.url, "com.example.app"));
    # a redirect to another app is refused
    def kind as string init "";
    try {
        oauth.codeFromRedirect($req, "other-app://callback?code=abc&state=" + $req.state);
    } catch (e) {
        $kind = $e.kind;
    }
    testing.assertEqual($kind, "oauth");
}

func testAuthorizeUsesPkce() {
    def cfg as oauth.Config init userConfig(CID, ["user-read-playback-state"]);
    def req as oauth.AuthRequest init authorize($cfg, "http://127.0.0.1:8000/callback");
    testing.assertTrue(strings.startsWith($req.url, "https://accounts.spotify.com/authorize?"));
    def q as map of string to string init uri.parseQuery(strings.split($req.url, "?")[1]);
    testing.assertEqual($q["response_type"], "code");
    testing.assertEqual($q["client_id"], CID);
    testing.assertEqual($q["redirect_uri"], "http://127.0.0.1:8000/callback");
    testing.assertEqual($q["scope"], "user-read-playback-state");
    testing.assertEqual($q["code_challenge_method"], "S256");
    testing.assertEqual($q["code_challenge"], s256($req.verifier));
    testing.assertEqual($q["state"], $req.state);
    testing.assertTrue(regex.matches('^[A-Za-z0-9._~-]{43,128}$', $req.verifier));
    # a fresh verifier every time
    testing.assertNotEqual(
        authorize($cfg, "http://127.0.0.1:8000/callback").verifier,
        $req.verifier);
}

func testAuthorizeRefusesLocalhost() {
    def cfg as oauth.Config init userConfig(CID, []);
    try {
        authorize($cfg, "http://localhost:8000/callback");
        missed();
    } catch (e) {
        isInput($e);
        testing.assertContains($e.message, "not localhost");
    }
}

func testCodeExchangeSendsTheVerifier() {
    def f as Fake init fake([tokenReply("at-1", "rt-1"), ok(USER)]);
    def cfg as oauth.Config init cfgOf($f);
    def req as oauth.AuthRequest init authorize($cfg, "http://127.0.0.1:8000/callback");
    def code as string init oauth.codeFromRedirect(
        $req,
        "http://127.0.0.1:8000/callback?code=abc&state=" + $req.state);
    def c as Client init userClient($cfg, oauth.exchangeCode($cfg, $req, $code), at($f));
    me($c);
    def seen as list of Seen init finish($f);
    def form as map of string to string init uri.parseQuery($seen[0].body);
    testing.assertEqual($form["grant_type"], "authorization_code");
    testing.assertEqual($form["code_verifier"], $req.verifier);
    testing.assertFalse(maps.has($form, "client_secret"));
    testing.assertEqual($seen[1].auth, "Bearer at-1");
}

# appSignIn is a sign-in on an app scheme without a dot.
func appSignIn(cfg as oauth.Config) {
    return authorize($cfg, "my-app-login://callback");
}

func testCodeExchangeOnAnAppScheme() {
    def f as Fake init fake([tokenReply("at-1", "rt-1"), ok(USER)]);
    def cfg as oauth.Config init cfgOf($f);
    def req as oauth.AuthRequest init appSignIn($cfg);
    def tok as oauth.Token init exchangeCode($cfg, $req, "abc");
    testing.assertEqual($tok.refreshToken, "rt-1");
    testing.assertEqual($tok.scope, "user-read-private");
    testing.assertFalse(oauth.isExpired($tok));
    me(userClient($cfg, $tok, at($f)));
    def seen as list of Seen init finish($f);
    testing.assertEqual(
        uri.parseQuery($seen[0].body),
        {
            "grant_type": "authorization_code",
            "code": "abc",
            "redirect_uri": "my-app-login://callback",
            "client_id": CID,
            "code_verifier": $req.verifier
        });
    testing.assertEqual($seen[1].auth, "Bearer at-1");
}

func testCodeExchangeOnALoopbackAddress() {
    def f as Fake init fake([tokenReply("at-1", "rt-1")]);
    def cfg as oauth.Config init cfgOf($f);
    def req as oauth.AuthRequest init authorize($cfg, "http://127.0.0.1:8000/callback");
    testing.assertEqual(exchangeCode($cfg, $req, "abc").accessToken, "at-1");
    def seen as list of Seen init finish($f);
    testing.assertEqual(
        uri.parseQuery($seen[0].body)["redirect_uri"],
        "http://127.0.0.1:8000/callback");
}

func testARefusedAppSchemeExchangeIsAnOAuthError() {
    def f as Fake init fake([
        reply(400, '{"error":"invalid_grant","error_description":"Invalid authorization code"}'),
        reply(503, "<html>")
    ]);
    def cfg as oauth.Config init cfgOf($f);
    def req as oauth.AuthRequest init appSignIn($cfg);
    try {
        exchangeCode($cfg, $req, "abc");
        missed();
    } catch (e) {
        testing.assertEqual($e.kind, "oauth");
        testing.assertEqual($e.errorCode, "invalid_grant");
        testing.assertEqual($e.status, 400);
    }
    try {
        exchangeCode($cfg, $req, "abc");
        missed();
    } catch (e) {
        testing.assertEqual($e.kind, "oauth");
        testing.assertEqual($e.status, 503);
    }
    finish($f);
}

func testAMalformedAppSchemeTokenIsRefused() {
    def bodies as list of string init [
        "null",
        "not json",
        '{"token_type":"Bearer"}',
        '{"access_token":"a"}',
        '{"access_token":7,"token_type":"Bearer"}',
        '{"access_token":"a","token_type":"Bearer","expires_in":0}',
        '{"access_token":"a","token_type":"Bearer","expires_in":"3600"}'
    ];
    for (def body in $bodies) {
        def f as Fake init fake([ok($body)]);
        def cfg as oauth.Config init cfgOf($f);
        try {
            exchangeCode($cfg, appSignIn($cfg), "abc");
            missed();
        } catch (e) {
            testing.assertEqual($e.kind, "spotify");
            testing.assertEqual($e.reason, "reply");
        }
        finish($f);
    }
}

func testCodeExchangeRefusesBadInput() {
    def cfg as oauth.Config init userConfig(CID, []);
    def req as oauth.AuthRequest init appSignIn($cfg);
    try {
        exchangeCode($cfg, $req, "");
        missed();
    } catch (e) {
        isInput($e);
    }
    def elsewhere as oauth.Config init $cfg;
    $elsewhere.tokenUrl = "http://example.org/token";
    try {
        exchangeCode($elsewhere, $req, "abc");
        missed();
    } catch (e) {
        isInput($e);
    }
    $req.redirectUri = "http://localhost:8000/callback";
    try {
        exchangeCode($cfg, $req, "abc");
        missed();
    } catch (e) {
        isInput($e);
    }
}

func testAppClientUsesClientCredentials() {
    def f as Fake init fake([
        tokenReply("app-1", ""),
        ok(TRACK),
        tokenReply("app-2", ""),
        ok(TRACK)
    ]);
    def cfg as oauth.Config init configAt($f.url, CID, "s3cret", []);
    def c as Client init appClient($cfg, at($f));
    testing.assertTrue($c.appOnly);
    track($c, "11dFghVXANMlKmJXsNCbNl");
    # an expired application token is acquired again, not refreshed
    kv.set($c.tokens, TOKEN_KEY, json.encode(tok("app-1", 1)), 0);
    track($c, "11dFghVXANMlKmJXsNCbNl");
    def seen as list of Seen init finish($f);
    def form as map of string to string init uri.parseQuery($seen[0].body);
    testing.assertEqual($form["grant_type"], "client_credentials");
    testing.assertEqual($seen[1].auth, "Bearer app-1");
    testing.assertEqual(uri.parseQuery($seen[2].body)["grant_type"], "client_credentials");
    testing.assertEqual($seen[3].auth, "Bearer app-2");
}

func testAppClientNeedsTheSecret() {
    try {
        appClient(configAt("https://accounts.spotify.com", CID, "", []));
        missed();
    } catch (e) {
        isInput($e);
    }
}

func testTokenEndpointRefusalIsAnOAuthError() {
    def f as Fake init fake([
        reply(400, '{"error":"invalid_client","error_description":"Invalid client secret"}')
    ]);
    try {
        appClient(configAt($f.url, CID, "wrong", []));
        missed();
    } catch (e) {
        testing.assertEqual($e.kind, "oauth");
        testing.assertEqual($e.errorCode, "invalid_client");
        testing.assertFalse(strings.contains($e.message, "wrong"));
    }
    finish($f);
}

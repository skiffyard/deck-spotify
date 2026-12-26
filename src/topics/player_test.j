# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

# spotify - white-box tests for the player topic. Spliced into
# spotify_test.j via include.

func testPlayback() {
    def f as Fake init fake([ok(PLAYBACK), noContent()]);
    def c as Client init authed($f);
    def p as Playback init playback($c);
    testing.assertTrue($p.active);
    testing.assertTrue($p.isPlaying);
    testing.assertEqual($p.progressMs, 44272);
    testing.assertEqual($p.device.name, "Kitchen speaker");
    testing.assertEqual($p.device.type, "speaker");
    testing.assertEqual($p.device.volumePercent, 59);
    testing.assertEqual($p.repeat, "off");
    testing.assertEqual($p.contextUri, "spotify:album:0tGPJ0bkWOUmH7MEOR77qc");
    testing.assertEqual($p.item.name, "Cut To The Feeling");
    # 204: nothing plays anywhere
    testing.assertFalse(playback($c).active);
    def seen as list of Seen init finish($f);
    testing.assertEqual($seen[0].path, "/v1/me/player");
    testing.assertEqual($seen[0].query, "additional_types=track,episode");
}

func testNowPlayingDevicesQueue() {
    def f as Fake init fake([
        ok('{"timestamp":1,"progress_ms":5,"is_playing":false,"item":' + EPISODE +
            ',"currently_playing_type":"episode"}'),
        ok('{"devices":[' + DEVICE + ',{"id":null,"is_active":false,"name":"Phone",' +
            '"type":"Smartphone","volume_percent":null,"supports_volume":false}]}'),
        ok('{"currently_playing":' + TRACK + ',"queue":[' + TRACK + ',' + EPISODE + ']}')
    ]);
    def c as Client init authed($f);
    def p as Playback init nowPlaying($c);
    testing.assertEqual($p.kind, "episode");
    testing.assertEqual($p.device.id, "");
    def d as list of Device init devices($c);
    testing.assertEqual(len($d), 2);
    testing.assertEqual($d[1].volumePercent, -1);
    testing.assertEqual($d[1].id, "");
    def q as list of Track init queue($c);
    testing.assertEqual($q[1].kind, "episode");
    def seen as list of Seen init finish($f);
    testing.assertEqual($seen[0].path, "/v1/me/player/currently-playing");
    testing.assertEqual($seen[1].path, "/v1/me/player/devices");
    testing.assertEqual($seen[2].path, "/v1/me/player/queue");
}

func testRecentlyPlayed() {
    def played as string init '{"track":' + TRACK + ',"played_at":"2026-12-01T10:00:00.000Z",' +
        '"context":{"type":"album","uri":"spotify:album:0tGPJ0bkWOUmH7MEOR77qc"}}';
    def f as Fake init fake([ok(paged([$played], "", 1))]);
    def got as list of Played init recentlyPlayed(authed($f), 0);
    testing.assertEqual($got[0].playedAt, "2026-12-01T10:00:00.000Z");
    testing.assertEqual($got[0].contextUri, "spotify:album:0tGPJ0bkWOUmH7MEOR77qc");
    testing.assertEqual(finish($f)[0].query, "limit=50");
    def g as Fake init fake([]);
    try {
        recentlyPlayed(authed($g), 51);
        missed();
    } catch (e) {
        isInput($e);
    }
    finish($g);
}

func testCommands() {
    def f as Fake init fake([
        noContent(),
        noContent(),
        noContent(),
        noContent(),
        noContent(),
        noContent(),
        noContent(),
        noContent(),
        noContent(),
        noContent(),
        noContent(),
        noContent()
    ]);
    def c as Client init authed($f);
    def dev as string init "5fbb3ba6aa454b5534c4ba43a8c7e8e45a63ad0e";
    play($c, "");
    pause($c, $dev);
    skipToNext($c, "");
    skipToPrevious($c, $dev);
    seekTo($c, 25000, "");
    setVolume($c, 40, $dev);
    setShuffle($c, true, "");
    setRepeat($c, "context", "");
    addToQueue($c, "spotify:track:11dFghVXANMlKmJXsNCbNl", "");
    transfer($c, $dev, true);
    playUris($c, "", ["spotify:track:11dFghVXANMlKmJXsNCbNl"]);
    playContext($c, $dev, "spotify:album:0tGPJ0bkWOUmH7MEOR77qc", 2);
    def seen as list of Seen init finish($f);
    def want as list of string init [
        "PUT /v1/me/player/play ",
        "PUT /v1/me/player/pause device_id=" + $dev,
        "POST /v1/me/player/next ",
        "POST /v1/me/player/previous device_id=" + $dev,
        "PUT /v1/me/player/seek position_ms=25000",
        "PUT /v1/me/player/volume volume_percent=40&device_id=" + $dev,
        "PUT /v1/me/player/shuffle state=true",
        "PUT /v1/me/player/repeat state=context",
        "POST /v1/me/player/queue uri=spotify%3Atrack%3A11dFghVXANMlKmJXsNCbNl",
        "PUT /v1/me/player ",
        "PUT /v1/me/player/play ",
        "PUT /v1/me/player/play device_id=" + $dev
    ];
    for (def k in 0..len($want)) {
        testing.assertEqual(
            $seen[$k].method + " " + $seen[$k].path + " " + $seen[$k].query,
            $want[$k]);
    }
    def t as json.Value init json.decode($seen[9].body);
    testing.assertEqual(json.asString($t, "/device_ids/0"), $dev);
    testing.assertTrue(json.asBool($t, "/play"));
    testing.assertEqual(
        json.asString(json.decode($seen[10].body), "/uris/0"),
        "spotify:track:11dFghVXANMlKmJXsNCbNl");
    def ctx as json.Value init json.decode($seen[11].body);
    testing.assertEqual(
        json.asString($ctx, "/context_uri"),
        "spotify:album:0tGPJ0bkWOUmH7MEOR77qc");
    testing.assertEqual(json.asInt($ctx, "/offset/position"), 2);
}

func testPlayerForbiddenIsPremium() {
    def f as Fake init fake([
        reply(
            403,
            '{"error":{"status":403,"message":"Player command failed: Premium required",' +
                '"reason":"PREMIUM_REQUIRED"}}')
    ]);
    try {
        pause(authed($f), "");
        missed();
    } catch (e) {
        def x as SpotifyError init spOf($e);
        testing.assertEqual($x.reason, "premium");
        testing.assertEqual($x.apiReason, "PREMIUM_REQUIRED");
        testing.assertContains($x.message, "(PREMIUM_REQUIRED)");
    }
    finish($f);
}

func testPlayerNotFoundIsNoDevice() {
    def f as Fake init fake([refusal(404, "Player command failed: No active device found")]);
    try {
        play(authed($f), "");
        missed();
    } catch (e) {
        testing.assertEqual(spOf($e).reason, "no-device");
        testing.assertEqual($e.status, 404);
    }
    finish($f);
}

func testCommandsRefuseBadInput() {
    def f as Fake init fake([]);
    def c as Client init authed($f);
    try {
        setVolume($c, 101, "");
        missed();
    } catch (e) {
        isInput($e);
    }
    try {
        seekTo($c, -1, "");
        missed();
    } catch (e) {
        isInput($e);
    }
    try {
        setRepeat($c, "all", "");
        missed();
    } catch (e) {
        isInput($e);
    }
    try {
        pause($c, "a/b");
        missed();
    } catch (e) {
        isInput($e);
    }
    try {
        transfer($c, "", false);
        missed();
    } catch (e) {
        isInput($e);
    }
    try {
        addToQueue($c, "spotify:album:0tGPJ0bkWOUmH7MEOR77qc", "");
        missed();
    } catch (e) {
        isInput($e);
    }
    try {
        playContext($c, "", "spotify:track:11dFghVXANMlKmJXsNCbNl", 0);
        missed();
    } catch (e) {
        isInput($e);
    }
    try {
        playUris($c, "", []);
        missed();
    } catch (e) {
        isInput($e);
    }
    finish($f);
}

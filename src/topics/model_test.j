# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

# spotify - white-box tests for the model topic. Spliced into spotify_test.j
# via include.

func testIds() {
    testing.assertTrue(isValidId("11dFghVXANMlKmJXsNCbNl"));
    for (def badId in [
        "",
        "11dFghVXANMlKmJXsNCbN",
        "11dFghVXANMlKmJXsNCbNl1",
        "11dFghVXANMlKmJXsNCb/l",
        "../../me/player/pause"
    ]) {
        testing.assertFalse(isValidId($badId));
    }
}

func testUris() {
    testing.assertTrue(isValidUri("spotify:track:11dFghVXANMlKmJXsNCbNl"));
    testing.assertTrue(isValidUri("spotify:user:wizzler"));
    testing.assertFalse(isValidUri("spotify:local:a:b:c:180"));
    testing.assertFalse(isValidUri("spotify:track:short"));
    testing.assertFalse(isValidUri("https://open.spotify.com/track/11dFghVXANMlKmJXsNCbNl"));
    testing.assertEqual(
        uriOf("album", "4aawyAB9vmqN3uQ7FjRGTy"),
        "spotify:album:4aawyAB9vmqN3uQ7FjRGTy");
    testing.assertEqual(idOf("spotify:artist:0TnOYISbd1XYRBk9myaseg"), "0TnOYISbd1XYRBk9myaseg");
    try {
        uriOf("song", "4aawyAB9vmqN3uQ7FjRGTy");
        missed();
    } catch (e) {
        isInput($e);
    }
    try {
        idOf("spotify:track");
        missed();
    } catch (e) {
        isInput($e);
    }
}

func testCheckUris() {
    testing.assertEqual(len(checkUris(["spotify:track:11dFghVXANMlKmJXsNCbNl"], 1, ["track"])), 1);
    for (def args in [[], ["spotify:album:4aawyAB9vmqN3uQ7FjRGTy"]]) {
        try {
            checkUris($args, 1, ["track"]);
            missed();
        } catch (e) {
            isInput($e);
        }
    }
    try {
        checkUris(
            ["spotify:track:11dFghVXANMlKmJXsNCbNl", "spotify:track:11dFghVXANMlKmJXsNCbNl"],
            1,
            ["track"]);
        missed();
    } catch (e) {
        isInput($e);
    }
}

func testTrackDecoder() {
    def t as Track init trackFrom(json.decode(TRACK), "", "t");
    testing.assertEqual($t.kind, "track");
    testing.assertEqual($t.id, "11dFghVXANMlKmJXsNCbNl");
    testing.assertEqual($t.name, "Cut To The Feeling");
    testing.assertEqual($t.durationMs, 207959);
    testing.assertEqual($t.trackNumber, 1);
    testing.assertTrue($t.isPlayable);
    testing.assertEqual($t.album.id, "0tGPJ0bkWOUmH7MEOR77qc");
    testing.assertEqual($t.album.releaseDate, "2017-05-26");
    testing.assertEqual($t.album.images[0].width, 640);
    testing.assertEqual($t.artists[0].name, "Carly Rae Jepsen");
    testing.assertEqual($t.externalUrl, "https://open.spotify.com/track/11dFghVXANMlKmJXsNCbNl");
}

func testEpisodeDecoder() {
    def t as Track init trackFrom(json.decode(EPISODE), "", "e");
    testing.assertEqual($t.kind, "episode");
    testing.assertEqual($t.id, "512ojhOuo1ktJprKbVcKyQ");
    testing.assertEqual($t.album.id, "");
    testing.assertEqual(len($t.artists), 0);
}

func testLocalTrackHasNoId() {
    def t as Track init trackFrom(
        json.decode('{"id":null,"name":"Demo","type":"track",' +
            '"uri":"spotify:local:Me:Demo:Demo:180","is_local":true,"duration_ms":180000}'),
        "",
        "l");
    testing.assertTrue($t.isLocal);
    testing.assertEqual($t.id, "");
}

func testDecodersNeedNoRemovedFields() {
    # no popularity, followers, email, country or product anywhere
    testing.assertEqual(artistFrom(json.decode(ARTIST), false, "a").genres[2], "pop");
    testing.assertEqual(
        albumFrom(json.decode(ALBUM), false, "a").label,
        "Mr.305/Polo Grounds Music/RCA Records");
    def u as User init userFrom(json.decode(USER), "u");
    testing.assertEqual($u.id, "wizzler");
    testing.assertEqual($u.accountId, "a1b2c3d4e5f60718293a4b5c6d7e8f90");
    testing.assertEqual(userFrom(json.decode('{"id":"x"}'), "u").displayName, "");
}

func testDecodersRefuseWrongTypes() {
    for (def badJson in [
        '{"id":"x","type":"track","name":3}',
        '{"type":"track","name":"no id"}',
        '{"id":"x","type":"track","duration_ms":-1}',
        '{"id":"x","type":"album"}',
        '[]'
    ]) {
        try {
            trackFrom(json.decode($badJson), "", "t");
            missed();
        } catch (e) {
            testing.assertEqual(spOf($e).reason, "reply");
        }
    }
}

func testAMissingTypeIsRefusedWhereAnEpisodeMayStand() {
    def bare as string init '{"id":"x","name":"n"}';
    testing.assertEqual(trackFrom(json.decode($bare), "track", "t").kind, "track");
    def seen as list of string init [];
    try {
        playlistItemFrom(json.decode('{"item":' + $bare + '}'), "p");
    } catch (e) {
        testing.assertEqual(spOf($e).reason, "reply");
        $seen[] = $e.message;
    }
    try {
        playbackFrom(json.decode('{"item":' + $bare + '}'), "n");
    } catch (e) {
        testing.assertEqual(spOf($e).reason, "reply");
        $seen[] = $e.message;
    }
    def f as Fake init fake([ok('{"queue":[' + $bare + ']}')]);
    try {
        queue(authed($f));
    } catch (e) {
        testing.assertEqual(spOf($e).reason, "reply");
        $seen[] = $e.message;
    }
    finish($f);
    testing.assertEqual(len($seen), 3);
    for (def m in $seen) {
        testing.assertContains($m, "an item without a type");
    }
}

func testPlaylistDecoderReadsBothCounts() {
    def p as Playlist init playlistFrom(json.decode(PLAYLIST), "p");
    testing.assertEqual($p.totalItems, 5);
    testing.assertEqual($p.ownerId, "jmperezperez");
    testing.assertEqual($p.ownerName, "JMPerez²");
    testing.assertTrue($p.public);
    def old as Playlist init playlistFrom(json.decode('{"id":"x","tracks":{"total":7}}'), "p");
    testing.assertEqual($old.totalItems, 7);
}

func testPlaylistItemDecoder() {
    def it as PlaylistItem init playlistItemFrom(json.decode(entry(TRACK)), "i");
    testing.assertEqual($it.addedBy, "jmperezperez");
    testing.assertEqual($it.track.id, "11dFghVXANMlKmJXsNCbNl");
    def gone as PlaylistItem init playlistItemFrom(json.decode(entry("null")), "i");
    testing.assertEqual($gone.track.kind, "");
    # the field's name before the 2026 rename
    def old as PlaylistItem init playlistItemFrom(
        json.decode('{"added_at":"","track":' +
            EPISODE + '}'),
        "i");
    testing.assertEqual($old.track.kind, "episode");
}

func testListOfSkipsNulls() {
    def v as json.Value init json.decode('{"tracks":[' + TRACK + ',null]}');
    testing.assertEqual(len(listOf($v, "/tracks", "t")), 1);
}

# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

# spotify - white-box tests for the playlists topic. Spliced into
# spotify_test.j via include.

func testMyPlaylistsAndPlaylist() {
    def f as Fake init fake([ok(paged([PLAYLIST], "", 1)), ok(PLAYLIST)]);
    def c as Client init authed($f);
    testing.assertEqual(myPlaylists($c, 0)[0].name, "Spotify Web API Testing playlist");
    def p as Playlist init playlist($c, "3cEYpjA9oz9GiPac4AsH4n");
    testing.assertEqual(
        $p.snapshotId,
        "MTgsZWFmNmZiNTIzYTg4ODM0OGQzZWQzOGI4NTdkNTJlMjU0OWFkYTUxMA==");
    def seen as list of Seen init finish($f);
    testing.assertEqual($seen[0].path, "/v1/me/playlists");
    testing.assertEqual($seen[1].path, "/v1/playlists/3cEYpjA9oz9GiPac4AsH4n");
}

func testPlaylistItemsUsesTheItemsRoute() {
    def f as Fake init fake([ok(paged([entry(TRACK), entry(EPISODE), entry("null")], "", 3))]);
    def got as list of PlaylistItem init playlistItems(authed($f), "3cEYpjA9oz9GiPac4AsH4n", 0);
    testing.assertEqual(len($got), 3);
    testing.assertEqual($got[1].track.kind, "episode");
    def seen as list of Seen init finish($f);
    testing.assertEqual($seen[0].path, "/v1/playlists/3cEYpjA9oz9GiPac4AsH4n/items");
    testing.assertEqual($seen[0].query, "limit=100&additional_types=track,episode");
}

func testPlaylistWithALocalFile() {
    def f as Fake init fake([
        ok(paged(
            [
                LOCAL_ITEM,
                '{"added_at":"2026-03-02T10:00:00Z",' +
                    '"is_local":false,"item":' + TRACK + '}'
            ],
            "",
            2))
    ]);
    def got as list of PlaylistItem init playlistItems(authed($f), "3cEYpjA9oz9GiPac4AsH4n", 0);
    finish($f);
    testing.assertEqual(len($got), 2);
    testing.assertTrue($got[0].isLocal);
    testing.assertTrue($got[0].track.isLocal);
    testing.assertEqual($got[0].track.id, "");
    testing.assertEqual($got[0].track.name, "First Take");
    testing.assertEqual($got[0].track.uri, "spotify:local:Garage+Band:Demo+Tapes:First+Take:214");
    testing.assertEqual($got[0].track.album.id, "");
    testing.assertEqual($got[0].track.album.name, "Demo Tapes");
    testing.assertEqual($got[0].track.artists[0].id, "");
    testing.assertEqual($got[0].track.artists[0].name, "Garage Band");
    testing.assertFalse($got[1].isLocal);
    testing.assertEqual($got[1].track.id, "11dFghVXANMlKmJXsNCbNl");
    # the entry's is_local covers a track that does not repeat it
    def bare as PlaylistItem init playlistItemFrom(
        json.decode(strings.replace(LOCAL_ITEM, '"is_local":true,"name"', '"name"')),
        "t");
    testing.assertTrue($bare.track.isLocal);
    testing.assertEqual($bare.track.album.id, "");
    # a track that is not local still needs its album's and artists' ids
    try {
        trackFrom(
            json.decode(strings.replace(TRACK, '"id":"0tGPJ0bkWOUmH7MEOR77qc"', '"id":null')),
            "",
            "t");
        missed();
    } catch (e) {
        testing.assertEqual(spOf($e).reason, "reply");
    }
}

func testCreatePlaylist() {
    def f as Fake init fake([reply(201, PLAYLIST)]);
    def p as Playlist init createPlaylist(authed($f), "Road trip", "Summer 2026", false);
    testing.assertEqual($p.id, "3cEYpjA9oz9GiPac4AsH4n");
    def seen as list of Seen init finish($f);
    testing.assertEqual($seen[0].method, "POST");
    testing.assertEqual($seen[0].path, "/v1/me/playlists");
    def body as json.Value init json.decode($seen[0].body);
    testing.assertEqual(json.asString($body, "/name"), "Road trip");
    testing.assertFalse(json.asBool($body, "/public"));
    testing.assertEqual(json.asString($body, "/description"), "Summer 2026");
}

func testCreatePlaylistRefusesBadNames() {
    def f as Fake init fake([]);
    for (def name in ["", "  ", strings.replicate("x", 101), "a\nb"]) {
        try {
            createPlaylist(authed($f), $name, "", true);
            missed();
        } catch (e) {
            isInput($e);
        }
    }
    finish($f);
}

func testAddItems() {
    def f as Fake init fake([
        reply(201, '{"snapshot_id":"abc"}'),
        reply(201, '{"snapshot_id":"abd"}')
    ]);
    def c as Client init authed($f);
    testing.assertEqual(
        addItems(
            $c,
            "3cEYpjA9oz9GiPac4AsH4n",
            ["spotify:track:4iV5W9uYEdYUVa79Axb7Rh", "spotify:episode:512ojhOuo1ktJprKbVcKyQ"],
            -1),
        "abc");
    addItems($c, "3cEYpjA9oz9GiPac4AsH4n", ["spotify:track:4iV5W9uYEdYUVa79Axb7Rh"], 0);
    def seen as list of Seen init finish($f);
    testing.assertEqual($seen[0].path, "/v1/playlists/3cEYpjA9oz9GiPac4AsH4n/items");
    def body as json.Value init json.decode($seen[0].body);
    testing.assertEqual(json.length($body, "/uris"), 2);
    testing.assertFalse(json.has($body, "/position"));
    testing.assertEqual(json.asInt(json.decode($seen[1].body), "/position"), 0);
}

func testAddItemsRefusesBadInput() {
    def f as Fake init fake([]);
    def c as Client init authed($f);
    for (def uris in [[], ["spotify:album:4aawyAB9vmqN3uQ7FjRGTy"], ["spotify:track:x"]]) {
        try {
            addItems($c, "3cEYpjA9oz9GiPac4AsH4n", $uris, -1);
            missed();
        } catch (e) {
            isInput($e);
        }
    }
    try {
        addItems($c, "3cEYpjA9oz9GiPac4AsH4n", ["spotify:track:4iV5W9uYEdYUVa79Axb7Rh"], -2);
        missed();
    } catch (e) {
        isInput($e);
    }
    finish($f);
}

func testAddItemsIsNotRetriedOnServerErrors() {
    def f as Fake init fake([refusal(502, "Bad gateway")]);
    try {
        addItems(
            authed($f),
            "3cEYpjA9oz9GiPac4AsH4n",
            ["spotify:track:4iV5W9uYEdYUVa79Axb7Rh"],
            -1);
        missed();
    } catch (e) {
        testing.assertEqual(spOf($e).status, 502);
    }
    testing.assertEqual(len(finish($f)), 1);
}

func testRemoveItems() {
    def f as Fake init fake([ok('{"snapshot_id":"abe"}')]);
    testing.assertEqual(
        removeItems(
            authed($f),
            "3cEYpjA9oz9GiPac4AsH4n",
            ["spotify:track:4iV5W9uYEdYUVa79Axb7Rh"],
            "abd"),
        "abe");
    def seen as list of Seen init finish($f);
    testing.assertEqual($seen[0].method, "DELETE");
    def body as json.Value init json.decode($seen[0].body);
    testing.assertEqual(
        json.asString($body, "/items/0/uri"),
        "spotify:track:4iV5W9uYEdYUVa79Axb7Rh");
    testing.assertEqual(json.asString($body, "/snapshot_id"), "abd");
}

func testChangeWithoutSnapshotIsMalformed() {
    def f as Fake init fake([ok('{}')]);
    try {
        removeItems(
            authed($f),
            "3cEYpjA9oz9GiPac4AsH4n",
            ["spotify:track:4iV5W9uYEdYUVa79Axb7Rh"],
            "");
        missed();
    } catch (e) {
        testing.assertEqual(spOf($e).reason, "reply");
    }
    finish($f);
}

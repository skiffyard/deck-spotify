# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

# spotify - white-box tests for the catalog topic. Spliced into
# spotify_test.j via include.

/**
 * A search reply: one paging object under the type's key.
 *
 * @param kind {string} `tracks`, `albums`, ...
 * @param items {list of string} the result objects
 * @param next {string} the next page's URL; "" for none
 * @return {Canned} the reply
 */
func found(kind as string, items as list of string, next as string) {
    return ok('{"' + $kind + '":' + paged($items, $next, 100) + '}');
}

func testSearchTracksSendsTheQuery() {
    def f as Fake init fake([found("tracks", [TRACK], "")]);
    def got as list of Track init searchTracks(
        authedWith($f, Options{market: "AT"}),
        "artist:Carly Rae Jepsen year:2017",
        3);
    def seen as list of Seen init finish($f);
    testing.assertEqual(len($got), 1);
    testing.assertEqual($seen[0].path, "/v1/search");
    def q as map of string to string init paramsOf($seen[0]);
    testing.assertEqual($q["q"], "artist:Carly Rae Jepsen year:2017");
    testing.assertEqual($q["type"], "track");
    testing.assertEqual($q["limit"], "3");
    testing.assertEqual($q["market"], "AT");
}

func testSearchPagesOfTen() {
    def srv as httpd.Server init listening();
    def base as string init "http://" + httpd.address($srv);
    def ten as list of string init [];
    for (def k in 0..10) {
        $ten[] = ALBUM;
    }
    def f as Fake init serveOn(
        $srv,
        [
            found("albums", $ten, $base + "/v1/search?q=x&type=album&offset=10&limit=10"),
            found("albums", $ten, $base + "/v1/search?q=x&type=album&offset=20&limit=10")
        ]);
    def got as list of Album init searchAlbums(authed($f), "x", 15);
    def seen as list of Seen init finish($f);
    testing.assertEqual(len($got), 15);
    testing.assertEqual(paramsOf($seen[0])["limit"], "10");
    testing.assertEqual(len($seen), 2);
}

func testSearchArtistsAndPlaylists() {
    def f as Fake init fake([
        found("artists", [ARTIST], ""),
        found("playlists", ["null", PLAYLIST], "")
    ]);
    def c as Client init authed($f);
    testing.assertEqual(searchArtists($c, "Pitbull", 0)[0].id, "0TnOYISbd1XYRBk9myaseg");
    def p as list of Playlist init searchPlaylists($c, "testing", 0);
    def seen as list of Seen init finish($f);
    # the null result is left out
    testing.assertEqual(len($p), 1);
    testing.assertEqual(paramsOf($seen[1])["type"], "playlist");
    testing.assertEqual(paramsOf($seen[0])["limit"], "10");
}

func testSearchRefusesBadInput() {
    def f as Fake init fake([]);
    def c as Client init authed($f);
    def long as string init strings.replicate("a", 251);
    for (def q in ["", "   ", $long, "a\nb"]) {
        try {
            searchTracks($c, $q, 1);
            missed();
        } catch (e) {
            isInput($e);
        }
    }
    for (def most in [-1, 1001]) {
        try {
            searchTracks($c, "x", $most);
            missed();
        } catch (e) {
            isInput($e);
        }
    }
    finish($f);
}

func testLookups() {
    def f as Fake init fake([ok(TRACK), ok(ALBUM), ok(ARTIST)]);
    def c as Client init authedWith($f, Options{market: "from_token"});
    testing.assertEqual(track($c, "11dFghVXANMlKmJXsNCbNl").name, "Cut To The Feeling");
    testing.assertEqual(album($c, "4aawyAB9vmqN3uQ7FjRGTy").totalTracks, 18);
    testing.assertEqual(artist($c, "0TnOYISbd1XYRBk9myaseg").name, "Pitbull");
    def seen as list of Seen init finish($f);
    testing.assertEqual($seen[0].path, "/v1/tracks/11dFghVXANMlKmJXsNCbNl");
    testing.assertEqual($seen[0].query, "market=from_token");
    testing.assertEqual($seen[1].path, "/v1/albums/4aawyAB9vmqN3uQ7FjRGTy");
    testing.assertEqual($seen[2].path, "/v1/artists/0TnOYISbd1XYRBk9myaseg");
}

func testLookupRefusesAMalformedId() {
    def f as Fake init fake([]);
    try {
        track(authed($f), "../me");
        missed();
    } catch (e) {
        isInput($e);
    }
    finish($f);
}

func testSeveral() {
    def f as Fake init fake([
        ok('{"tracks":[' + TRACK + ',null]}'),
        ok('{"albums":[' + ALBUM + ']}'),
        ok('{"artists":[' + ARTIST + ']}')
    ]);
    def c as Client init authed($f);
    testing.assertEqual(len(tracks($c, ["11dFghVXANMlKmJXsNCbNl", "7a3LWj5xSFhFRYmztS8wgK"])), 1);
    testing.assertEqual(len(albums($c, ["4aawyAB9vmqN3uQ7FjRGTy"])), 1);
    testing.assertEqual(len(artists($c, ["0TnOYISbd1XYRBk9myaseg"])), 1);
    def seen as list of Seen init finish($f);
    testing.assertEqual($seen[0].query, "ids=11dFghVXANMlKmJXsNCbNl,7a3LWj5xSFhFRYmztS8wgK");
}

func testSeveralCaps() {
    def f as Fake init fake([]);
    def c as Client init authed($f);
    def many as list of string init [];
    for (def k in 0..21) {
        $many[] = "4aawyAB9vmqN3uQ7FjRGTy";
    }
    try {
        albums($c, $many);
        missed();
    } catch (e) {
        isInput($e);
    }
    try {
        tracks($c, []);
        missed();
    } catch (e) {
        isInput($e);
    }
    finish($f);
}

func testAlbumTracksAndArtistAlbums() {
    def track1 as string init '{"artists":[' + ARTIST_REF + '],"disc_number":1,' +
        '"duration_ms":1000,"explicit":false,"id":"11dFghVXANMlKmJXsNCbNl","name":"One",' +
        '"track_number":1,"type":"track","uri":"spotify:track:11dFghVXANMlKmJXsNCbNl"}';
    def f as Fake init fake([
        ok(paged([$track1], "", 1)),
        ok(paged([ALBUM_REF], "", 1)),
        ok(paged([ALBUM_REF], "", 1))
    ]);
    def c as Client init authed($f);
    testing.assertEqual(albumTracks($c, "4aawyAB9vmqN3uQ7FjRGTy", 0)[0].name, "One");
    testing.assertEqual(
        artistAlbums($c, "0TnOYISbd1XYRBk9myaseg", ["album", "single"], 5)[0].id,
        "0tGPJ0bkWOUmH7MEOR77qc");
    artistAlbums($c, "0TnOYISbd1XYRBk9myaseg", [], 0);
    def seen as list of Seen init finish($f);
    testing.assertEqual($seen[0].path, "/v1/albums/4aawyAB9vmqN3uQ7FjRGTy/tracks");
    testing.assertEqual($seen[0].query, "limit=50");
    testing.assertEqual($seen[1].query, "include_groups=album,single&limit=5");
    # Spotify refuses a limit over 10 here
    testing.assertEqual($seen[2].query, "limit=10");
}

func testArtistAlbumsRefusesAnUnknownGroup() {
    def f as Fake init fake([]);
    try {
        artistAlbums(authed($f), "0TnOYISbd1XYRBk9myaseg", ["mixtape"], 0);
        missed();
    } catch (e) {
        isInput($e);
    }
    finish($f);
}

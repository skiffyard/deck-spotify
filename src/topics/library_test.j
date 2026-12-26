# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

# spotify - white-box tests for the library topic. Spliced into
# spotify_test.j via include.

func testMe() {
    def f as Fake init fake([ok(USER)]);
    def u as User init me(authed($f));
    testing.assertEqual($u.displayName, "JM Wizzler");
    testing.assertEqual(finish($f)[0].path, "/v1/me");
}

func testSavedAlbums() {
    def saved as string init '{"added_at":"2026-02-01T00:00:00Z","album":' + ALBUM + '}';
    def f as Fake init fake([ok(paged([$saved], "", 1))]);
    def got as list of SavedAlbum init savedAlbums(authedWith($f, Options{market: "AT"}), 0);
    testing.assertEqual($got[0].addedAt, "2026-02-01T00:00:00Z");
    testing.assertEqual($got[0].album.name, "Global Warming");
    def seen as list of Seen init finish($f);
    testing.assertEqual($seen[0].path, "/v1/me/albums");
    testing.assertEqual($seen[0].query, "limit=50&market=AT");
}

func testSaveAndRemove() {
    def f as Fake init fake([ok(""), ok("")]);
    def c as Client init authed($f);
    def uris as list of string init [
        "spotify:track:7a3LWj5xSFhFRYmztS8wgK",
        "spotify:album:4aawyAB9vmqN3uQ7FjRGTy"
    ];
    saveToLibrary($c, $uris);
    removeFromLibrary($c, $uris);
    def seen as list of Seen init finish($f);
    testing.assertEqual($seen[0].method, "PUT");
    testing.assertEqual($seen[0].path, "/v1/me/library");
    testing.assertEqual(
        $seen[0].query,
        "uris=spotify%3Atrack%3A7a3LWj5xSFhFRYmztS8wgK,spotify%3Aalbum%3A4aawyAB9vmqN3uQ7FjRGTy");
    testing.assertEqual($seen[1].method, "DELETE");
    testing.assertEqual(paramsOf($seen[1])["uris"], strings.join($uris, ","));
}

func testLibraryBatchCap() {
    def f as Fake init fake([]);
    def many as list of string init [];
    for (def k in 0..41) {
        $many[] = "spotify:track:7a3LWj5xSFhFRYmztS8wgK";
    }
    try {
        saveToLibrary(authed($f), $many);
        missed();
    } catch (e) {
        isInput($e);
    }
    finish($f);
}

func testInLibrary() {
    def f as Fake init fake([ok("[false, true]"), ok("[true]")]);
    def c as Client init authed($f);
    def got as list of bool init inLibrary(
        $c,
        ["spotify:track:7a3LWj5xSFhFRYmztS8wgK", "spotify:artist:2takcwOaAZWiXQijPHIx7B"]);
    testing.assertEqual($got, [false, true]);
    try {
        inLibrary($c, ["spotify:track:7a3LWj5xSFhFRYmztS8wgK", "spotify:user:wizzler"]);
        missed();
    } catch (e) {
        testing.assertEqual(spOf($e).reason, "reply");
    }
    def seen as list of Seen init finish($f);
    testing.assertEqual($seen[0].path, "/v1/me/library/contains");
}

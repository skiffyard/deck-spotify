# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

# spotify - library: the signed-in user, the saved tracks and albums, and
# `/me/library`, which saves, removes and checks items of every kind. A user
# token only. Spliced into spotify.j via include.

/** The most URIs one `/me/library` request takes. */
export def const LIBRARY_BATCH as int init 40;

/**
 * The signed-in user's profile. Needs no scope.
 *
 * @param c {Client} a user client
 * @return {User} the user
 * @throws {SpotifyError} kind "spotify", the refusal's reason (`auth` for an application token)
 * @example
 *   io.printf("signed in as %s\n", spotify.me($c).displayName);
 */
export func me(c as Client) as User {
    return userFrom(api($c, "GET", "/me", ""), "GET /me");
}

/**
 * The user's saved tracks, newest first, following the pages. Scope
 * `user-library-read`.
 *
 * @param c {Client} a user client
 * @param most {int} how many; 0 for all (up to `Options.maxItems`)
 * @return {list of SavedTrack} the tracks with the time each was saved
 * @throws {SpotifyError} kind "spotify": reason `input` for a negative `most`, else the refusal's
 * @throws {Error} kind "limit" for more than `Options.maxItems` with `most` 0
 */
export func savedTracks(c as Client, most as int) as list of SavedTrack {
    checkMost($most);
    def params as map of string to string init {"limit": convert.toString(pageSize($most, 50))};
    def out as list of SavedTrack init [];
    for (def v in collect($c, "/me/tracks" + queryOf(marketed($c, $params)), "", $most)) {
        $out[] = SavedTrack{
            addedAt: text($v, "/added_at", "saved tracks"),
            track: trackFrom(object($v, "/track", "saved tracks"), "track", "saved tracks")
        };
    }
    return $out;
}

/**
 * The user's saved albums, newest first, following the pages. Scope
 * `user-library-read`.
 *
 * @param c {Client} a user client
 * @param most {int} how many; 0 for all (up to `Options.maxItems`)
 * @return {list of SavedAlbum} the albums with the time each was saved
 * @throws {SpotifyError} kind "spotify": reason `input` for a negative `most`, else the refusal's
 * @throws {Error} kind "limit" for more than `Options.maxItems` with `most` 0
 */
export func savedAlbums(c as Client, most as int) as list of SavedAlbum {
    checkMost($most);
    def params as map of string to string init {"limit": convert.toString(pageSize($most, 50))};
    def out as list of SavedAlbum init [];
    for (def v in collect($c, "/me/albums" + queryOf(marketed($c, $params)), "", $most)) {
        $out[] = SavedAlbum{
            addedAt: text($v, "/added_at", "saved albums"),
            album: albumFrom(object($v, "/album", "saved albums"), false, "saved albums")
        };
    }
    return $out;
}

# libraryRoute is `/me/library` (or a sub-path) with the URIs checked.
func libraryRoute(path as string, uris as list of string) {
    checkUris($uris, LIBRARY_BATCH, URI_KINDS);
    return $path + queryOf({"uris": strings.join($uris, ",")});
}

/**
 * Save items to the user's library: tracks, albums, episodes, shows and
 * audiobooks (scope `user-library-modify`), artists and users (followed;
 * `user-follow-modify`), playlists (`playlist-modify-public`).
 *
 * @param c {Client} a user client
 * @param uris {list of string} 1 to `LIBRARY_BATCH` Spotify URIs
 * @return {null} nothing
 * @throws {SpotifyError} kind "spotify": reason `input` for no URIs, too many or a malformed one
 * @example
 *   spotify.saveToLibrary($c, ["spotify:track:11dFghVXANMlKmJXsNCbNl"]);
 */
export func saveToLibrary(c as Client, uris as list of string) as null {
    api($c, "PUT", libraryRoute("/me/library", $uris), "");
}

/**
 * Remove items from the user's library; the scopes as `saveToLibrary`.
 *
 * @param c {Client} a user client
 * @param uris {list of string} 1 to `LIBRARY_BATCH` Spotify URIs
 * @return {null} nothing
 * @throws {SpotifyError} kind "spotify": reason `input` for no URIs, too many or a malformed one
 */
export func removeFromLibrary(c as Client, uris as list of string) as null {
    api($c, "DELETE", libraryRoute("/me/library", $uris), "");
}

/**
 * Whether items are in the user's library. Scopes `user-library-read`,
 * `user-follow-read` (artists, users), `playlist-read-private` (playlists).
 *
 * @param c {Client} a user client
 * @param uris {list of string} 1 to `LIBRARY_BATCH` Spotify URIs
 * @return {list of bool} one answer per URI, in order
 * @throws {SpotifyError} kind "spotify": reason `input` for bad URIs, `reply` for an answer of
 *   another length
 */
export func inLibrary(c as Client, uris as list of string) as list of bool {
    def route as string init libraryRoute("/me/library/contains", $uris);
    def what as string init said("GET", $route);
    def v as json.Value init api($c, "GET", $route, "");
    if (json.typeOf($v) != "list" or json.length($v) != len($uris)) {
        malformed(
            $what,
            "the reply is not a list of " + convert.toString(len($uris)) +
                " booleans");
    }
    def out as list of bool init [];
    for (def k in 0..len($uris)) {
        if (json.typeOf($v, "/" + convert.toString($k)) != "bool") {
            malformed($what, "the reply is not a list of booleans");
        }
        $out[] = json.asBool($v, "/" + convert.toString($k));
    }
    return $out;
}

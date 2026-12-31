# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

# spotify - catalog: search and the lookups of tracks, albums and artists.
# Any token reaches them, an application's too. Spliced into spotify.j via
# include.

/** The largest `limit` of one search request. */
export def const SEARCH_PAGE as int init 10;

/** The most results one search reaches: `offset` + `limit` stays within it. */
export def const SEARCH_MAX as int init 1000;

/** The longest search query, in characters. */
export def const MAX_QUERY as int init 250;

/** The `include_groups` `artistAlbums` takes. */
export def const ALBUM_GROUPS as list of string init [
    "album",
    "single",
    "appears_on",
    "compilation"
];

# searched runs a search for one type and returns the result objects. `most`
# 0 is all Spotify serves, `SEARCH_MAX`.
func searched(c as Client, query as string, kind as string, most as int) {
    if (strings.trim($query) == "" or len($query) > MAX_QUERY or
        regex.matches('[\x00-\x1f\x7f]', $query)) {
        bad("a search query is 1 to " + convert.toString(MAX_QUERY) +
            " characters without control characters, got " + shown($query));
    }
    checkMost($most);
    if ($most > SEARCH_MAX) {
        bad("a search reaches at most " + convert.toString(SEARCH_MAX) + " results, got " +
            convert.toString($most));
    }
    def want as int init $most;
    if ($want == 0) {
        $want = SEARCH_MAX;
    }
    def params as map of string to string init {
        "q": $query,
        "type": $kind,
        "limit": convert.toString(pageSize($want, SEARCH_PAGE))
    };
    return collect($c, "/search" + queryOf(marketed($c, $params)), "/" + $kind + "s", $want);
}

/**
 * Search the catalog for tracks. The query takes Spotify's field filters
 * (`artist:`, `album:`, `year:`, `isrc:`, ...).
 *
 * @param c {Client} the client
 * @param query {string} the query, 1 to `MAX_QUERY` characters
 * @param most {int} how many results, at most `SEARCH_MAX`; 0 for all Spotify serves
 * @return {list of Track} the tracks, best match first
 * @throws {SpotifyError} kind "spotify": reason `input` for an empty or long query or `most` out of
 *   range, else the refusal's reason
 * @example
 *   for (def t in spotify.searchTracks($c, "artist:Lorde year:2025", 10)) {
 *       io.printf("%s  %s\n", $t.name, $t.externalUrl);
 *   }
 */
export func searchTracks(c as Client, query as string, most as int) as list of Track {
    def out as list of Track init [];
    for (def v in searched($c, $query, "track", $most)) {
        $out[] = trackFrom($v, "track", "search");
    }
    return $out;
}

/**
 * Search the catalog for albums.
 *
 * @param c {Client} the client
 * @param query {string} the query, 1 to `MAX_QUERY` characters
 * @param most {int} how many results, at most `SEARCH_MAX`; 0 for all Spotify serves
 * @return {list of Album} the albums (simplified), best match first
 * @throws {SpotifyError} kind "spotify": reason `input` for a bad query or `most`, else the
 *   refusal's reason
 */
export func searchAlbums(c as Client, query as string, most as int) as list of Album {
    def out as list of Album init [];
    for (def v in searched($c, $query, "album", $most)) {
        $out[] = albumFrom($v, false, "search");
    }
    return $out;
}

/**
 * Search the catalog for artists.
 *
 * @param c {Client} the client
 * @param query {string} the query, 1 to `MAX_QUERY` characters
 * @param most {int} how many results, at most `SEARCH_MAX`; 0 for all Spotify serves
 * @return {list of Artist} the artists, best match first
 * @throws {SpotifyError} kind "spotify": reason `input` for a bad query or `most`, else the
 *   refusal's reason
 */
export func searchArtists(c as Client, query as string, most as int) as list of Artist {
    def out as list of Artist init [];
    for (def v in searched($c, $query, "artist", $most)) {
        $out[] = artistFrom($v, false, "search");
    }
    return $out;
}

/**
 * Search for playlists. Spotify's own editorial and algorithmic playlists
 * are not served to Personal apps; results Spotify sends as null are left out.
 *
 * @param c {Client} the client
 * @param query {string} the query, 1 to `MAX_QUERY` characters
 * @param most {int} how many results, at most `SEARCH_MAX`; 0 for all Spotify serves
 * @return {list of Playlist} the playlists (simplified), best match first
 * @throws {SpotifyError} kind "spotify": reason `input` for a bad query or `most`, else the
 *   refusal's reason
 */
export func searchPlaylists(c as Client, query as string, most as int) as list of Playlist {
    def out as list of Playlist init [];
    for (def v in searched($c, $query, "playlist", $most)) {
        $out[] = playlistFrom($v, "search");
    }
    return $out;
}

# lookup fetches one catalog object by id.
func lookup(c as Client, path as string, id as string, what as string) {
    def route as string init $path + "/" + checkId($id, $what) + queryOf(marketed($c, {}));
    return object(api($c, "GET", $route, ""), "", said("GET", $route));
}

# several fetches up to `most` catalog objects by id, the reply's list at `ptr`.
func several(c as Client, path as string, ids as list of string, most as int, what as string) {
    def params as map of string to string init {"ids": checkIds($ids, $most, $what)};
    def route as string init $path + queryOf(marketed($c, $params));
    return listOf(api($c, "GET", $route, ""), $path, said("GET", $route));
}

/**
 * A track.
 *
 * @param c {Client} the client
 * @param id {string} the track id
 * @return {Track} the track
 * @throws {SpotifyError} kind "spotify": reason `input` for a malformed id, `not-found`, ...
 * @example
 *   def t as spotify.Track init spotify.track($c, "11dFghVXANMlKmJXsNCbNl");
 */
export func track(c as Client, id as string) as Track {
    return trackFrom(lookup($c, "/tracks", $id, "track"), "track", "track");
}

/**
 * Several tracks in one request. An id Spotify does not know is left out.
 *
 * @param c {Client} the client
 * @param ids {list of string} 1 to 50 track ids
 * @return {list of Track} the tracks, in the order asked
 * @throws {SpotifyError} kind "spotify": reason `input` for no ids, more than 50 or a malformed one
 */
export func tracks(c as Client, ids as list of string) as list of Track {
    def out as list of Track init [];
    for (def v in several($c, "/tracks", $ids, 50, "track")) {
        $out[] = trackFrom($v, "track", "tracks");
    }
    return $out;
}

/**
 * An album.
 *
 * @param c {Client} the client
 * @param id {string} the album id
 * @return {Album} the album
 * @throws {SpotifyError} kind "spotify": reason `input` for a malformed id, `not-found`, ...
 */
export func album(c as Client, id as string) as Album {
    return albumFrom(lookup($c, "/albums", $id, "album"), false, "album");
}

/**
 * Several albums in one request. An id Spotify does not know is left out.
 *
 * @param c {Client} the client
 * @param ids {list of string} 1 to 20 album ids
 * @return {list of Album} the albums, in the order asked
 * @throws {SpotifyError} kind "spotify": reason `input` for no ids, more than 20 or a malformed one
 */
export func albums(c as Client, ids as list of string) as list of Album {
    def out as list of Album init [];
    for (def v in several($c, "/albums", $ids, 20, "album")) {
        $out[] = albumFrom($v, false, "albums");
    }
    return $out;
}

/**
 * An album's tracks, following the pages.
 *
 * @param c {Client} the client
 * @param id {string} the album id
 * @param most {int} how many; 0 for all (up to `Options.maxItems`)
 * @return {list of Track} the tracks (simplified: no album), in album order
 * @throws {SpotifyError} kind "spotify": reason `input` for a malformed id or negative `most`
 * @throws {Error} kind "limit" for more tracks than `Options.maxItems` with `most` 0
 */
export func albumTracks(c as Client, id as string, most as int) as list of Track {
    checkMost($most);
    def params as map of string to string init {"limit": convert.toString(pageSize($most, 50))};
    def route as string init "/albums/" + checkId($id, "album") + "/tracks" +
        queryOf(marketed($c, $params));
    def out as list of Track init [];
    for (def v in collect($c, $route, "", $most)) {
        $out[] = trackFrom($v, "track", "album tracks");
    }
    return $out;
}

/**
 * An artist.
 *
 * @param c {Client} the client
 * @param id {string} the artist id
 * @return {Artist} the artist
 * @throws {SpotifyError} kind "spotify": reason `input` for a malformed id, `not-found`, ...
 */
export func artist(c as Client, id as string) as Artist {
    return artistFrom(lookup($c, "/artists", $id, "artist"), false, "artist");
}

/**
 * Several artists in one request. An id Spotify does not know is left out.
 *
 * @param c {Client} the client
 * @param ids {list of string} 1 to 50 artist ids
 * @return {list of Artist} the artists, in the order asked
 * @throws {SpotifyError} kind "spotify": reason `input` for no ids, more than 50 or a malformed one
 */
export func artists(c as Client, ids as list of string) as list of Artist {
    def out as list of Artist init [];
    for (def v in several($c, "/artists", $ids, 50, "artist")) {
        $out[] = artistFrom($v, false, "artists");
    }
    return $out;
}

/**
 * An artist's albums, following the pages.
 *
 * @param c {Client} the client
 * @param id {string} the artist id
 * @param groups {list of string} which of `ALBUM_GROUPS`; [] for all
 * @param most {int} how many; 0 for all (up to `Options.maxItems`)
 * @return {list of Album} the albums (simplified)
 * @throws {SpotifyError} kind "spotify": reason `input` for a malformed id, an unknown group or
 *   negative `most`
 * @throws {Error} kind "limit" for more albums than `Options.maxItems` with `most` 0
 */
export func artistAlbums(
    c as Client,
    id as string,
    groups as list of string,
    most as int) as list of Album {
    checkMost($most);
    for (def g in $groups) {
        if (not lists.contains(ALBUM_GROUPS, $g)) {
            bad("an album group is album, single, appears_on or compilation, got " + shown($g));
        }
    }
    def params as map of string to string init {};
    if (len($groups) > 0) {
        $params["include_groups"] = strings.join($groups, ",");
    }
    # Spotify's largest limit here
    $params["limit"] = convert.toString(pageSize($most, 10));
    def route as string init "/artists/" + checkId($id, "artist") + "/albums" +
        queryOf(marketed($c, $params));
    def out as list of Album init [];
    for (def v in collect($c, $route, "", $most)) {
        $out[] = albumFrom($v, false, "artist albums");
    }
    return $out;
}

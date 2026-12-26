# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

# spotify - playlists: the user's playlists, one playlist and its items,
# creating one, adding and removing items. Spliced into spotify.j via
# include.

/** The most URIs one add or remove request takes. */
export def const PLAYLIST_BATCH as int init 100;

/** The longest playlist name, in characters. */
export def const MAX_PLAYLIST_NAME as int init 100;

/** The longest playlist description, in characters. */
export def const MAX_DESCRIPTION as int init 300;

/**
 * The playlists the user owns or follows, following the pages. Scope
 * `playlist-read-private` for private ones, `playlist-read-collaborative`
 * for collaborative ones.
 *
 * @param c {Client} a user client
 * @param most {int} how many; 0 for all (up to `Options.maxItems`)
 * @return {list of Playlist} the playlists (simplified)
 * @throws {SpotifyError} kind "spotify": reason `input` for a negative `most`, else the refusal's
 * @throws {Error} kind "limit" for more than `Options.maxItems` with `most` 0
 * @example
 *   for (def p in spotify.myPlaylists($c, 0)) {
 *       io.printf("%s (%d)\n", $p.name, $p.totalItems);
 *   }
 */
export func myPlaylists(c as Client, most as int) as list of Playlist {
    checkMost($most);
    def route as string init "/me/playlists" +
        queryOf({"limit": convert.toString(pageSize($most, 50))});
    def out as list of Playlist init [];
    for (def v in collect($c, $route, "", $most)) {
        $out[] = playlistFrom($v, "playlists");
    }
    return $out;
}

/**
 * A playlist, without its items (`playlistItems` reads them). Spotify's own
 * editorial playlists answer 404 to Personal apps.
 *
 * @param c {Client} the client
 * @param id {string} the playlist id
 * @return {Playlist} the playlist
 * @throws {SpotifyError} kind "spotify": reason `input` for a malformed id, `not-found`, ...
 */
export func playlist(c as Client, id as string) as Playlist {
    def route as string init "/playlists/" + checkId($id, "playlist") +
        queryOf(marketed($c, {}));
    return playlistFrom(api($c, "GET", $route, ""), said("GET", $route));
}

/**
 * A playlist's items (tracks and episodes), following the pages. Scope
 * `playlist-read-private` for a private playlist.
 *
 * @param c {Client} the client
 * @param id {string} the playlist id
 * @param most {int} how many; 0 for all (up to `Options.maxItems`)
 * @return {list of PlaylistItem} the items, in playlist order
 * @throws {SpotifyError} kind "spotify": reason `input` for a malformed id or negative `most`
 * @throws {Error} kind "limit" for more than `Options.maxItems` with `most` 0
 */
export func playlistItems(c as Client, id as string, most as int) as list of PlaylistItem {
    checkMost($most);
    def params as map of string to string init {
        "limit": convert.toString(pageSize($most, 100)),
        "additional_types": "track,episode"
    };
    def route as string init "/playlists/" + checkId($id, "playlist") + "/items" +
        queryOf(marketed($c, $params));
    def out as list of PlaylistItem init [];
    for (def v in collect($c, $route, "", $most)) {
        $out[] = playlistItemFrom($v, "playlist items");
    }
    return $out;
}

/**
 * Create a playlist for the signed-in user. Scope `playlist-modify-public`
 * for a public one, `playlist-modify-private` for a private one.
 *
 * @param c {Client} a user client
 * @param name {string} the name, 1 to `MAX_PLAYLIST_NAME` characters
 * @param description {string} the description, at most `MAX_DESCRIPTION` characters; "" for none
 * @param public {bool} whether it shows on the user's profile
 * @return {Playlist} the new playlist
 * @throws {SpotifyError} kind "spotify": reason `input` for a bad name or description
 * @example
 *   def p as spotify.Playlist init spotify.createPlaylist($c, "Road trip", "", false);
 */
export func createPlaylist(
    c as Client,
    name as string,
    description as string,
    public as bool) as Playlist {
    if (strings.trim($name) == "" or len($name) > MAX_PLAYLIST_NAME or
        regex.matches('[\x00-\x1f\x7f]', $name)) {
        bad("a playlist name is 1 to " + convert.toString(MAX_PLAYLIST_NAME) +
            " characters without control characters, got " + shown($name));
    }
    if (len($description) > MAX_DESCRIPTION or regex.matches('[\x00-\x1f\x7f]', $description)) {
        bad("a playlist description is at most " + convert.toString(MAX_DESCRIPTION) +
            " characters without control characters or line breaks");
    }
    def body as json.Value init json.set(json.map(), "/name", $name);
    $body = json.set($body, "/public", $public);
    if ($description != "") {
        $body = json.set($body, "/description", $description);
    }
    return playlistFrom(api($c, "POST", "/me/playlists", json.encode($body)), "POST /me/playlists");
}

# snapshotOf reads the `snapshot_id` of a change's reply.
func snapshotOf(v as json.Value, what as string) {
    return required(object($v, "", $what), "/snapshot_id", $what);
}

/**
 * Add tracks or episodes to a playlist. Scope `playlist-modify-public` or
 * `playlist-modify-private`. Not tried again on a 5xx: it may have been done.
 *
 * @param c {Client} a user client
 * @param id {string} the playlist id
 * @param uris {list of string} 1 to `PLAYLIST_BATCH` track or episode URIs
 * @param position {int} the zero-based index to insert at; -1 to append
 * @return {string} the playlist's new snapshot id
 * @throws {SpotifyError} kind "spotify": reason `input` for a malformed id or URI, too many URIs or
 *   a position below -1
 * @example
 *   spotify.addItems($c, $p.id, ["spotify:track:11dFghVXANMlKmJXsNCbNl"], -1);
 */
export func addItems(c as Client, id as string, uris as list of string, position as int) as string {
    def route as string init "/playlists/" + checkId($id, "playlist") + "/items";
    checkUris($uris, PLAYLIST_BATCH, ["track", "episode"]);
    if ($position < -1) {
        bad("the position is 0 or more, or -1 to append, got " + convert.toString($position));
    }
    def body as json.Value init json.set(json.map(), "/uris", json.list($uris));
    if ($position >= 0) {
        $body = json.set($body, "/position", $position);
    }
    return snapshotOf(api($c, "POST", $route, json.encode($body)), said("POST", $route));
}

/**
 * Remove every occurrence of tracks or episodes from a playlist. Scope
 * `playlist-modify-public` or `playlist-modify-private`.
 *
 * @param c {Client} a user client
 * @param id {string} the playlist id
 * @param uris {list of string} 1 to `PLAYLIST_BATCH` track or episode URIs
 * @param snapshotId {string} the version the removal applies to (`Playlist.snapshotId`); "" for
 *   the current one
 * @return {string} the playlist's new snapshot id
 * @throws {SpotifyError} kind "spotify": reason `input` for a malformed id or URI, or too many URIs
 */
export func removeItems(
    c as Client,
    id as string,
    uris as list of string,
    snapshotId as string) as string {
    def route as string init "/playlists/" + checkId($id, "playlist") + "/items";
    checkUris($uris, PLAYLIST_BATCH, ["track", "episode"]);
    if (regex.matches(SPACE_OR_CONTROL, $snapshotId) or len($snapshotId) > 256) {
        bad("a snapshot id holds no space or control character: " + shown($snapshotId));
    }
    def items as json.Value init json.list([]);
    for (def u in $uris) {
        $items = json.append($items, "", json.set(json.map(), "/uri", $u));
    }
    def body as json.Value init json.set(json.map(), "/items", $items);
    if ($snapshotId != "") {
        $body = json.set($body, "/snapshot_id", $snapshotId);
    }
    return snapshotOf(api($c, "DELETE", $route, json.encode($body)), said("DELETE", $route));
}

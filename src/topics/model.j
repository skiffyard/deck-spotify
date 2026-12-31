# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

# spotify - model: ids and URIs, the structs the typed calls return and
# their decoders. A decoder requires only the fields every tier receives:
# `popularity`, `followers` and the user's `email`, `country` and `product`
# are not read. Spliced into spotify.j via include.

/** The item kinds a Spotify URI names (`spotify:<kind>:<id>`). */
export def const URI_KINDS as list of string init [
    "track",
    "album",
    "artist",
    "playlist",
    "episode",
    "show",
    "audiobook",
    "user"
];

# a catalog or playlist id: 22 base-62 characters
def const ID_PATTERN as string init '^[0-9A-Za-z]{22}$';

# a user id: letters, digits, `.`, `_` and `-`
def const USER_PATTERN as string init '^[0-9A-Za-z._-]{1,64}$';

/**
 * An image: a cover, an artist picture, a profile picture.
 *
 * @field url {string} where it is
 * @field width {int} its width in pixels; 0 when Spotify names none
 * @field height {int} its height in pixels; 0 when Spotify names none
 */
export def struct Image {
    url as string,
    width as int,
    height as int
};

/**
 * An artist. A simplified artist (on a track or album) has no genres or images.
 *
 * @field id {string} the Spotify id
 * @field name {string} the name
 * @field uri {string} the Spotify URI
 * @field genres {list of string} the genres; [] when Spotify names none
 * @field images {list of Image} pictures, widest first
 * @field externalUrl {string} the artist's page on Spotify, the link back to show with its data
 */
export def struct Artist {
    id as string,
    name as string,
    uri as string,
    genres as list of string,
    images as list of Image,
    externalUrl as string
};

/**
 * An album. A simplified album (on a track, in a search) has no label.
 *
 * @field id {string} the Spotify id
 * @field name {string} the name
 * @field uri {string} the Spotify URI
 * @field albumType {string} `album`, `single` or `compilation`
 * @field releaseDate {string} `YYYY`, `YYYY-MM` or `YYYY-MM-DD`
 * @field totalTracks {int} the number of tracks
 * @field label {string} the label; "" when Spotify names none
 * @field artists {list of Artist} the album's artists, simplified
 * @field images {list of Image} the cover in several sizes, widest first
 * @field externalUrl {string} the album's page on Spotify
 */
export def struct Album {
    id as string,
    name as string,
    uri as string,
    albumType as string,
    releaseDate as string,
    totalTracks as int,
    label as string,
    artists as list of Artist,
    images as list of Image,
    externalUrl as string
};

/**
 * A track, or a podcast episode where a list holds both (a playlist, the
 * queue, the player): `kind` tells them apart, and an episode has no album
 * or artists.
 *
 * @field kind {string} `track` or `episode`
 * @field id {string} the Spotify id; "" for a local file
 * @field name {string} the name
 * @field uri {string} the Spotify URI (`spotify:local:...` for a local file)
 * @field durationMs {int} the length in milliseconds
 * @field explicit {bool} whether it has explicit lyrics or content
 * @field trackNumber {int} its number on its disc; 0 for an episode
 * @field discNumber {int} its disc; 0 for an episode
 * @field isPlayable {bool} whether it plays in the requested market (true when Spotify does not
 *   say)
 * @field isLocal {bool} whether it is a local file in a playlist
 * @field album {Album} its album; the zero value for an episode
 * @field artists {list of Artist} its artists, simplified; [] for an episode
 * @field externalUrl {string} its page on Spotify
 */
export def struct Track {
    kind as string,
    id as string,
    name as string,
    uri as string,
    durationMs as int,
    explicit as bool,
    trackNumber as int,
    discNumber as int,
    isPlayable as bool,
    isLocal as bool,
    album as Album,
    artists as list of Artist,
    externalUrl as string
};

/**
 * A playlist.
 *
 * @field id {string} the Spotify id
 * @field name {string} the name
 * @field uri {string} the Spotify URI
 * @field description {string} the description; "" for none
 * @field ownerId {string} the owner's user id
 * @field ownerName {string} the owner's display name; "" when Spotify names none
 * @field public {bool} whether it shows on the owner's profile (false when Spotify does not say)
 * @field collaborative {bool} whether others may change it
 * @field snapshotId {string} the version, for `removeItems`
 * @field totalItems {int} how many items it holds
 * @field images {list of Image} its cover
 * @field externalUrl {string} its page on Spotify
 */
export def struct Playlist {
    id as string,
    name as string,
    uri as string,
    description as string,
    ownerId as string,
    ownerName as string,
    public as bool,
    collaborative as bool,
    snapshotId as string,
    totalItems as int,
    images as list of Image,
    externalUrl as string
};

/**
 * One entry of a playlist.
 *
 * @field addedAt {string} when it was added (ISO 8601); "" for old playlists
 * @field addedBy {string} the user id that added it; "" when Spotify names none
 * @field isLocal {bool} whether it is a local file
 * @field track {Track} the track or episode; `kind` "" when it is no longer available
 */
export def struct PlaylistItem {
    addedAt as string,
    addedBy as string,
    isLocal as bool,
    track as Track
};

/**
 * A track in the user's library.
 *
 * @field addedAt {string} when it was saved (ISO 8601)
 * @field track {Track} the track
 */
export def struct SavedTrack {
    addedAt as string,
    track as Track
};

/**
 * An album in the user's library.
 *
 * @field addedAt {string} when it was saved (ISO 8601)
 * @field album {Album} the album
 */
export def struct SavedAlbum {
    addedAt as string,
    album as Album
};

/**
 * The signed-in user.
 *
 * @field id {string} the user id
 * @field accountId {string} Spotify's stable, pseudonymous account id, for linking accounts; ""
 *   when Spotify names none
 * @field displayName {string} the display name; "" for none
 * @field uri {string} the Spotify URI
 * @field images {list of Image} the profile picture
 * @field externalUrl {string} the profile's page on Spotify
 */
export def struct User {
    id as string,
    accountId as string,
    displayName as string,
    uri as string,
    images as list of Image,
    externalUrl as string
};

# --- ids and URIs ---------------------------------------------------------------

/**
 * Whether a string is a Spotify catalog or playlist id: 22 letters and digits.
 *
 * @param id {string} the id
 * @return {bool} whether it is one
 * @example
 *   spotify.isValidId("11dFghVXANMlKmJXsNCbNl");   # true
 */
export func isValidId(id as string) as bool {
    return regex.matches(ID_PATTERN, $id);
}

/**
 * Whether a string is a Spotify URI of one of `URI_KINDS`:
 * `spotify:track:<id>`, `spotify:user:<user id>`, ...
 *
 * @param uri {string} the URI
 * @return {bool} whether it is one
 * @example
 *   spotify.isValidUri("spotify:album:4aawyAB9vmqN3uQ7FjRGTy");   # true
 */
export func isValidUri(uri as string) as bool {
    def parts as list of string init strings.split($uri, ":");
    if (len($parts) != 3 or $parts[0] != "spotify" or not lists.contains(URI_KINDS, $parts[1])) {
        return false;
    }
    if ($parts[1] == "user") {
        return regex.matches(USER_PATTERN, $parts[2]);
    }
    return isValidId($parts[2]);
}

/**
 * The Spotify URI of an item.
 *
 * @param kind {string} one of `URI_KINDS`
 * @param id {string} its id
 * @return {string} `spotify:<kind>:<id>`
 * @throws {SpotifyError} kind "spotify", reason `input`, for another kind or a malformed id
 * @example
 *   spotify.uriOf("track", "11dFghVXANMlKmJXsNCbNl");   # "spotify:track:11dFghVXANMlKmJXsNCbNl"
 */
export func uriOf(kind as string, id as string) as string {
    def u as string init "spotify:" + $kind + ":" + $id;
    if (not isValidUri($u)) {
        bad("not a " + plain($kind, SHOWN) + " id: " + shown($id));
    }
    return $u;
}

/**
 * The id in a Spotify URI.
 *
 * @param uri {string} the URI
 * @return {string} the id
 * @throws {SpotifyError} kind "spotify", reason `input`, for a malformed URI
 * @example
 *   spotify.idOf("spotify:track:11dFghVXANMlKmJXsNCbNl");   # "11dFghVXANMlKmJXsNCbNl"
 */
export func idOf(uri as string) as string {
    checkUri($uri);
    return strings.split($uri, ":")[2];
}

# checkId refuses a malformed catalog or playlist id; it is then a URL path
# segment as it is.
func checkId(id as string, what as string) {
    if (not isValidId($id)) {
        bad("a " + $what + " id is 22 letters and digits, got " + shown($id));
    }
    return $id;
}

# checkIds refuses an empty list, one longer than `most`, or a malformed id.
func checkIds(ids as list of string, most as int, what as string) {
    if (len($ids) == 0 or len($ids) > $most) {
        bad("1 to " + convert.toString($most) + " " + $what + " ids, got " +
            convert.toString(len($ids)));
    }
    for (def id in $ids) {
        checkId($id, $what);
    }
    return strings.join($ids, ",");
}

# checkUri refuses a malformed Spotify URI.
func checkUri(uri as string) {
    if (not isValidUri($uri)) {
        bad("not a Spotify URI (spotify:<kind>:<id>): " + shown($uri));
    }
    return $uri;
}

# checkUris refuses an empty list, one longer than `most`, a malformed URI,
# or one of a kind not in `kinds`.
func checkUris(uris as list of string, most as int, kinds as list of string) {
    if (len($uris) == 0 or len($uris) > $most) {
        bad("1 to " + convert.toString($most) + " URIs, got " + convert.toString(len($uris)));
    }
    for (def u in $uris) {
        checkUri($u);
        if (not lists.contains($kinds, strings.split($u, ":")[1])) {
            bad("a URI of a " + strings.join($kinds, ", ") + " here, got " + shown($u));
        }
    }
    return $uris;
}

# --- decoders -------------------------------------------------------------------

# imagesFrom reads an optional list of images.
func imagesFrom(v as json.Value, ptr as string, what as string) {
    def out as list of Image init [];
    for (def n in nodes($v, $ptr, $what)) {
        $out[] = Image{
            url: required($n, "/url", $what),
            width: number($n, "/width", $what),
            height: number($n, "/height", $what)
        };
    }
    return $out;
}

# idFrom reads an object's id: required, but null or absent on a local
# file's track, album and artists (Spotify sends `null` there).
func idFrom(v as json.Value, local as bool, what as string) {
    if ($local) {
        return text($v, "/id", $what);
    }
    return required($v, "/id", $what);
}

# artistFrom reads an artist object, full or simplified; `local` for one on
# a local file, which has no id.
func artistFrom(v as json.Value, local as bool, what as string) {
    object($v, "", $what);
    return Artist{
        id: idFrom($v, $local, $what),
        name: text($v, "/name", $what),
        uri: text($v, "/uri", $what),
        genres: texts($v, "/genres", $what),
        images: imagesFrom($v, "/images", $what),
        externalUrl: text($v, "/external_urls/spotify", $what)
    };
}

# artistsFrom reads an optional list of artist objects.
func artistsFrom(v as json.Value, ptr as string, local as bool, what as string) {
    def out as list of Artist init [];
    for (def n in nodes($v, $ptr, $what)) {
        $out[] = artistFrom($n, $local, $what);
    }
    return $out;
}

# albumFrom reads an album object, full or simplified; `local` for the album
# of a local file, which has no id.
func albumFrom(v as json.Value, local as bool, what as string) {
    object($v, "", $what);
    return Album{
        id: idFrom($v, $local, $what),
        name: text($v, "/name", $what),
        uri: text($v, "/uri", $what),
        albumType: text($v, "/album_type", $what),
        releaseDate: text($v, "/release_date", $what),
        totalTracks: number($v, "/total_tracks", $what),
        label: text($v, "/label", $what),
        artists: artistsFrom($v, "/artists", $local, $what),
        images: imagesFrom($v, "/images", $what),
        externalUrl: text($v, "/external_urls/spotify", $what)
    };
}

# trackFrom reads a track or episode object. A local file (`is_local`) has
# no id, and neither have its album and artists. `fallback` is the kind of an
# object without `type`: "track" where the endpoint returns tracks only, ""
# (refused) where an episode may stand.
func trackFrom(v as json.Value, fallback as string, what as string) {
    object($v, "", $what);
    def kind as string init text($v, "/type", $what);
    if ($kind == "") {
        $kind = $fallback;
    }
    if ($kind == "") {
        malformed($what, "an item without a type");
    }
    if ($kind != "track" and $kind != "episode") {
        malformed($what, "an item of type " + shown($kind) + " where a track or episode belongs");
    }
    def isLocal as bool init flag($v, "/is_local", $what);
    def id as string init idFrom($v, $isLocal, $what);
    def playable as bool init true;
    if (json.typeOf($v, "/is_playable") != "missing") {
        $playable = flag($v, "/is_playable", $what);
    }
    def onAlbum as Album;
    if (json.typeOf($v, "/album") == "map") {
        $onAlbum = albumFrom(json.get($v, "/album"), $isLocal, $what);
    }
    return Track{
        kind: $kind,
        id: $id,
        name: text($v, "/name", $what),
        uri: text($v, "/uri", $what),
        durationMs: number($v, "/duration_ms", $what),
        explicit: flag($v, "/explicit", $what),
        trackNumber: number($v, "/track_number", $what),
        discNumber: number($v, "/disc_number", $what),
        isPlayable: $playable,
        isLocal: $isLocal,
        album: $onAlbum,
        artists: artistsFrom($v, "/artists", $isLocal, $what),
        externalUrl: text($v, "/external_urls/spotify", $what)
    };
}

# playlistFrom reads a playlist object, full or simplified. The item count
# is under `items` (`tracks` before the 2026 rename, still sent).
func playlistFrom(v as json.Value, what as string) {
    object($v, "", $what);
    def total as int init 0;
    if (json.typeOf($v, "/items/total") != "missing") {
        $total = number($v, "/items/total", $what);
    } elseif (json.typeOf($v, "/tracks/total") != "missing") {
        $total = number($v, "/tracks/total", $what);
    }
    return Playlist{
        id: required($v, "/id", $what),
        name: text($v, "/name", $what),
        uri: text($v, "/uri", $what),
        description: text($v, "/description", $what),
        ownerId: text($v, "/owner/id", $what),
        ownerName: text($v, "/owner/display_name", $what),
        public: flag($v, "/public", $what),
        collaborative: flag($v, "/collaborative", $what),
        snapshotId: text($v, "/snapshot_id", $what),
        totalItems: $total,
        images: imagesFrom($v, "/images", $what),
        externalUrl: text($v, "/external_urls/spotify", $what)
    };
}

# playlistItemFrom reads a playlist entry: the item under `item` (`track`
# before the 2026 rename); null when it is no longer available.
func playlistItemFrom(v as json.Value, what as string) {
    object($v, "", $what);
    def t as Track;
    def ptr as string init "/item";
    if (json.typeOf($v, "/item") == "missing") {
        $ptr = "/track";
    }
    def local as bool init flag($v, "/is_local", $what);
    if (json.typeOf($v, $ptr) == "map") {
        def item as json.Value init json.get($v, $ptr);
        # the entry's is_local marks its track too, should the track not say
        if ($local and json.typeOf($item, "/is_local") == "missing") {
            $item = json.set($item, "/is_local", json.scalar(true));
        }
        $t = trackFrom($item, "", $what);
    } elseif (json.typeOf($v, $ptr) != "null" and json.typeOf($v, $ptr) != "missing") {
        malformed($what, $ptr + " is not an object");
    }
    return PlaylistItem{
        addedAt: text($v, "/added_at", $what),
        addedBy: text($v, "/added_by/id", $what),
        isLocal: $local,
        track: $t
    };
}

# userFrom reads a user object.
func userFrom(v as json.Value, what as string) {
    object($v, "", $what);
    return User{
        id: required($v, "/id", $what),
        accountId: text($v, "/account_id", $what),
        displayName: text($v, "/display_name", $what),
        uri: text($v, "/uri", $what),
        images: imagesFrom($v, "/images", $what),
        externalUrl: text($v, "/external_urls/spotify", $what)
    };
}

# listOf reads the list of objects at `ptr` of a reply, each JSON null left
# out (a "get several" reply holds null for an id Spotify does not know).
func listOf(v as json.Value, ptr as string, what as string) {
    if (json.typeOf($v, $ptr) != "list") {
        malformed($what, $ptr + " is not a list");
    }
    def out as list of json.Value init [];
    for (def k in 0..json.length($v, $ptr)) {
        def item as json.Value init json.get($v, $ptr + "/" + convert.toString($k));
        if (json.typeOf($item) == "null") {
            continue;
        }
        if (json.typeOf($item) != "map") {
            malformed($what, $ptr + "/" + convert.toString($k) + " is not an object");
        }
        $out[] = $item;
    }
    return $out;
}

# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

# spotify - player: what plays where, the devices, the queue, recently played,
# and remote control of a device the user is signed in on. Control only: the
# deck never streams audio. Spotify's player needs Premium; its 403 is reason
# "premium", its 404 reason "no-device". Spliced into spotify.j via include.

/** The repeat modes `setRepeat` takes. */
export def const REPEAT_MODES as list of string init ["track", "context", "off"];

/**
 * A device the user can play on.
 *
 * @field id {string} the device id; "" when Spotify withholds it
 * @field name {string} its name
 * @field type {string} `computer`, `smartphone`, `speaker`, ...
 * @field isActive {bool} whether it is the current device
 * @field isPrivateSession {bool} whether it is in a private session
 * @field isRestricted {bool} whether it refuses Web API commands
 * @field volumePercent {int} its volume, 0 to 100; -1 when unknown
 * @field supportsVolume {bool} whether `setVolume` works on it
 */
export def struct Device {
    id as string,
    name as string,
    type as string,
    isActive as bool,
    isPrivateSession as bool,
    isRestricted as bool,
    volumePercent as int,
    supportsVolume as bool
};

/**
 * What the user's player is doing.
 *
 * @field active {bool} whether a device is playing or paused at all; false: every other field is
 *   its zero value
 * @field isPlaying {bool} whether it plays now
 * @field progressMs {int} how far into the item, in milliseconds
 * @field timestamp {int} when Spotify took this state, Unix milliseconds
 * @field device {Device} the device; its zero value from `nowPlaying`
 * @field shuffle {bool} whether shuffle is on
 * @field repeat {string} `off`, `track` or `context`; "" from `nowPlaying`
 * @field contextUri {string} the album, playlist or artist it plays from; "" for none
 * @field kind {string} `track`, `episode`, `ad` or `unknown`
 * @field item {Track} the track or episode; `kind` "" for an ad or nothing
 */
export def struct Playback {
    active as bool,
    isPlaying as bool,
    progressMs as int,
    timestamp as int,
    device as Device,
    shuffle as bool,
    repeat as string,
    contextUri as string,
    kind as string,
    item as Track
};

/**
 * A track the user played.
 *
 * @field playedAt {string} when (ISO 8601)
 * @field track {Track} the track
 * @field contextUri {string} what it played from; "" for none
 */
export def struct Played {
    playedAt as string,
    track as Track,
    contextUri as string
};

# a device id: no space, `/`, `?`, `#` or `%`
def const DEVICE_PATTERN as string init '^[0-9A-Za-z._-]{1,256}$';

# deviceFrom reads a device object.
func deviceFrom(v as json.Value, what as string) {
    object($v, "", $what);
    def volume as int init -1;
    if (json.typeOf($v, "/volume_percent") == "int") {
        $volume = number($v, "/volume_percent", $what);
        if ($volume > 100) {
            malformed($what, "/volume_percent is over 100");
        }
    } elseif (json.typeOf($v, "/volume_percent") != "null" and
        json.typeOf($v, "/volume_percent") != "missing") {
        malformed($what, "/volume_percent is not an integer");
    }
    return Device{
        id: text($v, "/id", $what),
        name: text($v, "/name", $what),
        type: strings.lower(text($v, "/type", $what)),
        isActive: flag($v, "/is_active", $what),
        isPrivateSession: flag($v, "/is_private_session", $what),
        isRestricted: flag($v, "/is_restricted", $what),
        volumePercent: $volume,
        supportsVolume: flag($v, "/supports_volume", $what)
    };
}

# playbackFrom reads a playback state; JSON null (a 204) is no playback.
func playbackFrom(v as json.Value, what as string) {
    def p as Playback;
    if (json.typeOf($v) == "null") {
        return $p;
    }
    object($v, "", $what);
    $p.active = true;
    $p.isPlaying = flag($v, "/is_playing", $what);
    $p.progressMs = number($v, "/progress_ms", $what);
    $p.timestamp = number($v, "/timestamp", $what);
    if (json.typeOf($v, "/device") == "map") {
        $p.device = deviceFrom(json.get($v, "/device"), $what);
    }
    $p.shuffle = flag($v, "/shuffle_state", $what);
    $p.repeat = text($v, "/repeat_state", $what);
    $p.contextUri = text($v, "/context/uri", $what);
    $p.kind = text($v, "/currently_playing_type", $what);
    if (json.typeOf($v, "/item") == "map") {
        $p.item = trackFrom(json.get($v, "/item"), "", $what);
    }
    return $p;
}

/**
 * The player's state: device, item, progress, shuffle and repeat. Scope
 * `user-read-playback-state`.
 *
 * @param c {Client} a user client
 * @return {Playback} the state; `active` false when nothing plays anywhere
 * @throws {SpotifyError} kind "spotify": reason `premium` for Spotify's 403, else the refusal's
 * @example
 *   def p as spotify.Playback init spotify.playback($c);
 *   if ($p.active) {
 *       io.printf("%s on %s\n", $p.item.name, $p.device.name);
 *   }
 */
export func playback(c as Client) as Playback {
    def route as string init "/me/player" +
        queryOf(marketed($c, {"additional_types": "track,episode"}));
    return playbackFrom(api($c, "GET", $route, ""), said("GET", $route));
}

/**
 * What plays now, without the device. Scope `user-read-currently-playing`
 * or `user-read-playback-state`.
 *
 * @param c {Client} a user client
 * @return {Playback} the state; `active` false when nothing plays
 * @throws {SpotifyError} kind "spotify", the refusal's reason
 */
export func nowPlaying(c as Client) as Playback {
    def route as string init "/me/player/currently-playing" +
        queryOf(marketed($c, {"additional_types": "track,episode"}));
    return playbackFrom(api($c, "GET", $route, ""), said("GET", $route));
}

/**
 * The devices the user can play on. Scope `user-read-playback-state`.
 *
 * @param c {Client} a user client
 * @return {list of Device} the devices
 * @throws {SpotifyError} kind "spotify", the refusal's reason
 */
export func devices(c as Client) as list of Device {
    def v as json.Value init api($c, "GET", "/me/player/devices", "");
    def out as list of Device init [];
    for (def n in listOf(object($v, "", "devices"), "/devices", "GET /me/player/devices")) {
        $out[] = deviceFrom($n, "devices");
    }
    return $out;
}

/**
 * What plays after the current item. Scope `user-read-playback-state`.
 *
 * @param c {Client} a user client
 * @return {list of Track} the queue, next first (tracks and episodes)
 * @throws {SpotifyError} kind "spotify", the refusal's reason
 */
export func queue(c as Client) as list of Track {
    def v as json.Value init api($c, "GET", "/me/player/queue", "");
    def out as list of Track init [];
    for (def n in listOf(object($v, "", "queue"), "/queue", "GET /me/player/queue")) {
        $out[] = trackFrom($n, "", "queue");
    }
    return $out;
}

/**
 * The tracks the user played last, newest first (Spotify keeps 50). Scope
 * `user-read-recently-played`.
 *
 * @param c {Client} a user client
 * @param most {int} how many, at most 50; 0 for all 50
 * @return {list of Played} the plays
 * @throws {SpotifyError} kind "spotify": reason `input` for `most` out of range
 */
export func recentlyPlayed(c as Client, most as int) as list of Played {
    checkMost($most);
    if ($most > 50) {
        bad("Spotify keeps the last 50 plays, got most " + convert.toString($most));
    }
    def want as int init $most;
    if ($want == 0) {
        $want = 50;
    }
    def route as string init "/me/player/recently-played" +
        queryOf({"limit": convert.toString($want)});
    def out as list of Played init [];
    for (def v in collect($c, $route, "", $want)) {
        $out[] = Played{
            playedAt: text($v, "/played_at", "recently played"),
            track: trackFrom(object($v, "/track", "recently played"), "track", "recently played"),
            contextUri: text($v, "/context/uri", "recently played")
        };
    }
    return $out;
}

# deviceParams is the `device_id` parameter; none for "" (the active device).
func deviceParams(deviceId as string) {
    def params as map of string to string init {};
    if ($deviceId != "") {
        if (not regex.matches(DEVICE_PATTERN, $deviceId)) {
            bad("a device id is letters, digits, . _ and -, got " + shown($deviceId));
        }
        $params["device_id"] = $deviceId;
    }
    return $params;
}

# command sends one player command and ignores its (empty) reply.
func command(
    c as Client,
    method as string,
    path as string,
    params as map of string to string,
    body as string) {
    api($c, $method, "/me/player" + $path + queryOf($params), $body);
}

/**
 * Resume playback. Scope `user-modify-playback-state`, Premium.
 *
 * @param c {Client} a user client
 * @param deviceId {string} the device; "" for the active one
 * @return {null} nothing
 * @throws {SpotifyError} kind "spotify": reason `premium` (Spotify's 403: no Premium, or a device
 *   refusing commands), `no-device` (its 404), ...
 * @example
 *   spotify.play($c, "");
 */
export func play(c as Client, deviceId as string) as null {
    command($c, "PUT", "/play", deviceParams($deviceId), "");
}

/**
 * Play tracks or episodes, replacing what plays. Scope
 * `user-modify-playback-state`, Premium.
 *
 * @param c {Client} a user client
 * @param deviceId {string} the device; "" for the active one
 * @param uris {list of string} 1 to 100 track or episode URIs
 * @return {null} nothing
 * @throws {SpotifyError} kind "spotify": reason `input` for bad URIs, `premium`, `no-device`, ...
 */
export func playUris(c as Client, deviceId as string, uris as list of string) as null {
    def params as map of string to string init deviceParams($deviceId);
    checkUris($uris, 100, ["track", "episode"]);
    def body as json.Value init json.set(json.map(), "/uris", json.list($uris));
    command($c, "PUT", "/play", $params, json.encode($body));
}

/**
 * Play an album, playlist, artist or show, from one of its items. Scope
 * `user-modify-playback-state`, Premium.
 *
 * @param c {Client} a user client
 * @param deviceId {string} the device; "" for the active one
 * @param contextUri {string} the album, playlist, artist or show URI
 * @param position {int} the zero-based item to start at; 0 for the first
 * @return {null} nothing
 * @throws {SpotifyError} kind "spotify": reason `input` for a bad URI or position, `premium`, ...
 */
export func playContext(
    c as Client,
    deviceId as string,
    contextUri as string,
    position as int) as null {
    def params as map of string to string init deviceParams($deviceId);
    checkUris([$contextUri], 1, ["album", "playlist", "artist", "show"]);
    if ($position < 0) {
        bad("the position is 0 or more, got " + convert.toString($position));
    }
    def body as json.Value init json.set(json.map(), "/context_uri", $contextUri);
    if ($position > 0) {
        $body = json.set($body, "/offset", json.set(json.map(), "/position", $position));
    }
    command($c, "PUT", "/play", $params, json.encode($body));
}

/**
 * Pause playback. Scope `user-modify-playback-state`, Premium.
 *
 * @param c {Client} a user client
 * @param deviceId {string} the device; "" for the active one
 * @return {null} nothing
 * @throws {SpotifyError} kind "spotify": reason `premium`, `no-device`, ...
 */
export func pause(c as Client, deviceId as string) as null {
    command($c, "PUT", "/pause", deviceParams($deviceId), "");
}

/**
 * Skip to the next item. Scope `user-modify-playback-state`, Premium. Not
 * tried again on a 5xx: a second request would skip twice.
 *
 * @param c {Client} a user client
 * @param deviceId {string} the device; "" for the active one
 * @return {null} nothing
 * @throws {SpotifyError} kind "spotify": reason `premium`, `no-device`, ...
 */
export func skipToNext(c as Client, deviceId as string) as null {
    command($c, "POST", "/next", deviceParams($deviceId), "");
}

/**
 * Skip to the previous item. Scope `user-modify-playback-state`, Premium.
 *
 * @param c {Client} a user client
 * @param deviceId {string} the device; "" for the active one
 * @return {null} nothing
 * @throws {SpotifyError} kind "spotify": reason `premium`, `no-device`, ...
 */
export func skipToPrevious(c as Client, deviceId as string) as null {
    command($c, "POST", "/previous", deviceParams($deviceId), "");
}

/**
 * Jump to a position in the current item. Scope
 * `user-modify-playback-state`, Premium.
 *
 * @param c {Client} a user client
 * @param positionMs {int} the position in milliseconds, 0 or more
 * @param deviceId {string} the device; "" for the active one
 * @return {null} nothing
 * @throws {SpotifyError} kind "spotify": reason `input` for a negative position, `premium`, ...
 */
export func seekTo(c as Client, positionMs as int, deviceId as string) as null {
    if ($positionMs < 0) {
        bad("the position is 0 ms or more, got " + convert.toString($positionMs));
    }
    def params as map of string to string init {"position_ms": convert.toString($positionMs)};
    command($c, "PUT", "/seek", maps.merge($params, deviceParams($deviceId)), "");
}

/**
 * Set the volume. Scope `user-modify-playback-state`, Premium; the device
 * must support it (`Device.supportsVolume`).
 *
 * @param c {Client} a user client
 * @param percent {int} 0 to 100
 * @param deviceId {string} the device; "" for the active one
 * @return {null} nothing
 * @throws {SpotifyError} kind "spotify": reason `input` for a volume out of range, `premium`, ...
 */
export func setVolume(c as Client, percent as int, deviceId as string) as null {
    if ($percent < 0 or $percent > 100) {
        bad("the volume is 0 to 100, got " + convert.toString($percent));
    }
    def params as map of string to string init {"volume_percent": convert.toString($percent)};
    command($c, "PUT", "/volume", maps.merge($params, deviceParams($deviceId)), "");
}

/**
 * Turn shuffle on or off. Scope `user-modify-playback-state`, Premium.
 *
 * @param c {Client} a user client
 * @param on {bool} whether to shuffle
 * @param deviceId {string} the device; "" for the active one
 * @return {null} nothing
 * @throws {SpotifyError} kind "spotify": reason `premium`, `no-device`, ...
 */
export func setShuffle(c as Client, on as bool, deviceId as string) as null {
    def params as map of string to string init {"state": convert.toString($on)};
    command($c, "PUT", "/shuffle", maps.merge($params, deviceParams($deviceId)), "");
}

/**
 * Set the repeat mode. Scope `user-modify-playback-state`, Premium.
 *
 * @param c {Client} a user client
 * @param mode {string} one of `REPEAT_MODES`
 * @param deviceId {string} the device; "" for the active one
 * @return {null} nothing
 * @throws {SpotifyError} kind "spotify": reason `input` for another mode, `premium`, ...
 */
export func setRepeat(c as Client, mode as string, deviceId as string) as null {
    if (not lists.contains(REPEAT_MODES, $mode)) {
        bad("the repeat mode is track, context or off, got " + shown($mode));
    }
    def params as map of string to string init {"state": $mode};
    command($c, "PUT", "/repeat", maps.merge($params, deviceParams($deviceId)), "");
}

/**
 * Add a track or episode to the end of the queue. Scope
 * `user-modify-playback-state`, Premium. Not tried again on a 5xx.
 *
 * @param c {Client} a user client
 * @param uri {string} the track or episode URI
 * @param deviceId {string} the device; "" for the active one
 * @return {null} nothing
 * @throws {SpotifyError} kind "spotify": reason `input` for a bad URI, `premium`, `no-device`, ...
 */
export func addToQueue(c as Client, uri as string, deviceId as string) as null {
    checkUris([$uri], 1, ["track", "episode"]);
    def params as map of string to string init {"uri": $uri};
    command($c, "POST", "/queue", maps.merge($params, deviceParams($deviceId)), "");
}

/**
 * Move playback to another device. Scope `user-modify-playback-state`,
 * Premium.
 *
 * @param c {Client} a user client
 * @param deviceId {string} the device to play on
 * @param startPlaying {bool} start playing there; false keeps the current state
 * @return {null} nothing
 * @throws {SpotifyError} kind "spotify": reason `input` for an empty or malformed id, `premium`, ...
 */
export func transfer(c as Client, deviceId as string, startPlaying as bool) as null {
    if ($deviceId == "") {
        bad("transfer needs a device id");
    }
    deviceParams($deviceId);
    def body as json.Value init json.set(json.map(), "/device_ids", json.list([$deviceId]));
    $body = json.set($body, "/play", $startPlaying);
    command($c, "PUT", "", {}, json.encode($body));
}

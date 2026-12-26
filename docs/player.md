<!-- SPDX-License-Identifier: LGPL-3.0-only -->
<!-- SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev> -->

# Player

Remote control of a device the user is signed in on: what plays, where, and
the commands. Control only: the audio plays in the user's own Spotify™ app.
The player needs Premium, and on the Personal tier the app owner needs it for
every player request.

## State

```jennifer
def p as spotify.Playback init spotify.playback($c);
if ($p.active) {
    io.printf("%s on %s at %d ms\n", $p.item.name, $p.device.name, $p.progressMs);
} else {
    io.printf("nothing plays\n");
}
```

| Function | Returns | Scope |
|---|---|---|
| `playback(c)` | `Playback`: device, item, progress, shuffle, repeat, context | `user-read-playback-state` |
| `nowPlaying(c)` | `Playback` without device and repeat | `user-read-currently-playing` |
| `devices(c)` | `list of Device` | `user-read-playback-state` |
| `queue(c)` | `list of Track`, next first | `user-read-playback-state` |
| `recentlyPlayed(c, most)` | `list of Played`, at most the last 50 | `user-read-recently-played` |

Spotify answers 204 when nothing plays; the deck returns a `Playback` with
`active` false. `item.kind` tells a track from an episode.

## Commands

Scope `user-modify-playback-state`. A `deviceId` of `""` is the active
device.

| Function | Does |
|---|---|
| `play(c, deviceId)` | resume |
| `playUris(c, deviceId, uris)` | play 1 to 100 tracks or episodes |
| `playContext(c, deviceId, contextUri, position)` | play an album, playlist, artist or show from item `position` |
| `pause(c, deviceId)` | pause |
| `skipToNext(c, deviceId)`, `skipToPrevious(c, deviceId)` | skip |
| `seekTo(c, positionMs, deviceId)` | jump to a position |
| `setVolume(c, percent, deviceId)` | 0 to 100, on a device with `supportsVolume` |
| `setShuffle(c, on, deviceId)`, `setRepeat(c, mode, deviceId)` | shuffle; `track`, `context` or `off` |
| `addToQueue(c, uri, deviceId)` | queue a track or episode |
| `transfer(c, deviceId, startPlaying)` | move playback to another device |

Commands are not repeated after a 5xx (a second skip would skip twice); a
429 is, because Spotify did not process it.

## Player errors

Spotify reports player failures by status; the deck turns them into reasons:

| Status | `reason` | Means |
|---|---|---|
| 403 | `premium` | the account has no Premium (Spotify's case), or a scope is missing, or the device refuses commands |
| 404 | `no-device` | no active device: start Spotify somewhere, or pass a `deviceId` from `devices` |

```jennifer
try {
    spotify.pause($c, "");
} catch (e) {
    if ($e.kind == "spotify" and $e.reason == "no-device") {
        io.printf("start Spotify on a device first\n");
    } else {
        throw $e;
    }
}
```

`apiReason` keeps whatever `reason` string Spotify sent (`PREMIUM_REQUIRED`,
`NO_ACTIVE_DEVICE`, ...) for a message, but the current reference no longer
lists them, so the deck does not decide on them.

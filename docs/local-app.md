<!-- SPDX-License-Identifier: LGPL-3.0-only -->
<!-- SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev> -->

# A local app

A program on your own machine or home server can read and control your
Spotify™ player from behind a router. Every call goes out to Spotify over
https, so it needs no public address, port forwarding or domain.

| Task | Functions | Scopes |
|---|---|---|
| what plays | `playback` | `user-read-playback-state` |
| next, previous, pause, volume, queue | `skipToNext`, `skipToPrevious`, `pause`, `setVolume`, `addToQueue` | `user-modify-playback-state` |
| your playlists and their items | `myPlaylists`, `playlistItems` | `playlist-read-private`, `playlist-read-collaborative` |

The app controls the player of a device you are signed in on; it plays no
audio itself. The [player](player.md) needs Premium.

## Signing in once

[Get a client ID](signing-in.md#getting-a-client-id) with the redirect URI
`http://127.0.0.1:8000/callback`, then run the sign-in example of the deck's
repository:

```sh
SPOTIFY_CLIENT_ID=... jennifer run examples/signin.j
```

The redirect goes from your browser to the program on the same machine and
never crosses the router. The token lands in `spotify-token.json`; from then on
the app needs no browser, and renewed tokens are saved back to the file:

```jennifer
def cfg as oauth.Config init spotify.userConfig($id, []);
def c as spotify.Client init spotify.fromTokenFile($cfg, "spotify-token.json");
```

The scopes are fixed at the sign-in. To add one, add it to the list in
`signin.j` and sign in again.

## On a machine without a browser

Spotify refuses `http://` with a LAN address such as `192.168.1.20`, so the
browser has to reach the program through `127.0.0.1`:

| Way | How |
|---|---|
| tunnel | on the PC, `ssh -L 8000:127.0.0.1:8000 user@server`; in that session run `signin.j`, and open the printed URL on the PC |
| move the file | run `signin.j` on the PC, then move `spotify-token.json` to the server, readable by its user only |

Move the file, don't copy it: when one copy's refresh gets a new refresh
token, the other copy's stops working. For the same reason give each program a
sign-in and a token file of its own.

## Following what plays

The deck has no notification for a track change; ask for the state at an
interval:

```jennifer
use time;

def last as string init "";
while (true) {
    def p as spotify.Playback init spotify.playback($c);
    if ($p.active and $p.item.uri != $last) {
        $last = $p.item.uri;
        io.printf("%s\n", $p.item.name);
    }
    time.sleep(time.fromSeconds(10));
}
```

Spotify does not publish its limits, and the quota is shared by all apps of
one developer account: poll no more often than you need. The client waits out
a 429 by itself; reason `quota` means stop for as long as `retryAfter` says. A
long-running app also catches `"net"` and `"timeout"` around the call and
tries again at the next interval ([Errors and limits](errors.md)).

A command with no active device fails with reason `no-device`: start Spotify
on a device, or pass an id from `devices`.

## A web page on your network

If the app serves a page for your phone, everyone who reaches it controls your
player. Give it a login, and keep the token on the server: the page calls your
app, never Spotify.

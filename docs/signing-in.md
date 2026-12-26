<!-- SPDX-License-Identifier: LGPL-3.0-only -->
<!-- SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev> -->

# Signing in

Every request carries an OAuth2 token from Spotify's™ accounts service. The
grants are the core `oauth` module's; the deck builds its settings, checks
the redirect URI and keeps the token fresh.

| Token | Settings | Client | Reaches |
|---|---|---|---|
| the application's own (client credentials) | `appConfig(clientId, clientSecret)` | `appClient(cfg)` | the catalog only |
| a user's (authorization code with PKCE) | `userConfig(clientId, scopes)` | `userClient(cfg, token)`, `fromTokenFile(cfg, path)` | catalog, library, playlists, player |

The implicit grant is gone (Spotify removed it on 27 November 2025); the deck
offers no way to it.

## The application's token

```jennifer
def c as spotify.Client init spotify.appClient(spotify.appConfig($id, $secret));
def t as spotify.Track init spotify.track($c, "11dFghVXANMlKmJXsNCbNl");
```

The client secret stays on a machine you control: never in a program others
run, never in a public repository. An expired application token is acquired
again; it has no refresh token.

## A user's sign-in

```jennifer
use httpd;

def cfg as oauth.Config init spotify.userConfig($id,
    ["user-read-playback-state", "user-modify-playback-state"]);
def srv as httpd.Server init httpd.listen("127.0.0.1:8000");
def req as oauth.AuthRequest init spotify.authorize($cfg, "http://127.0.0.1:8000/callback");
io.printf("open %s\n", $req.url);
def tok as oauth.Token init oauth.exchangeCode($cfg, $req, oauth.awaitCode($req, $srv));
httpd.shutdown($srv);
def c as spotify.Client init spotify.userClient($cfg, $tok);
```

`authorize` makes a fresh PKCE verifier (S256) and `state` for each sign-in.
The code exchange sends the verifier and no secret. A program that receives
the redirect elsewhere reads the code with `oauth.codeFromRedirect`.

| Redirect URI | Accepted |
|---|---|
| `https://example.org/callback` | yes |
| `http://127.0.0.1:8000/callback`, `http://[::1]:8000/callback` | yes: loopback literal with a port |
| `com.example.app:/callback` | yes: an app scheme named like a reverse domain |
| `http://localhost:8000/callback` | no: Spotify refuses `localhost` |
| `http://127.0.0.1/callback` | no: a loopback URI needs a port |
| `http://example.org/callback` | no: plain http off the loopback |

`isValidRedirect` answers the same rules; `authorize` refuses a URI that
fails them (reason `input`) before anything is sent. The URI must also be
registered for the app in the Developer Dashboard.

## Scopes

Ask for what the program uses, nothing more. `userConfig` refuses a scope not
in `SCOPES`; `streaming` and `app-remote-control` are left out, since the deck
plays no audio.

| Feature | Scopes |
|---|---|
| `me` | none |
| saved tracks and albums, `inLibrary` | `user-library-read` (and `user-follow-read`, `playlist-read-private` for those kinds) |
| `saveToLibrary`, `removeFromLibrary` | `user-library-modify`, `user-follow-modify` (artists, users), `playlist-modify-public` (playlists) |
| private and collaborative playlists | `playlist-read-private`, `playlist-read-collaborative` |
| creating and changing playlists | `playlist-modify-public`, `playlist-modify-private` |
| player state, devices, queue | `user-read-playback-state` (`nowPlaying` also `user-read-currently-playing`) |
| player commands | `user-modify-playback-state` |
| `recentlyPlayed` | `user-read-recently-played` |

## Keeping the token

A user token lasts an hour. The client refreshes it when it has expired, and
once more when Spotify answers 401. Spotify may hand out a new refresh token
with a refresh; the old one then stops working, so the client keeps the new
one, and copies of the client share it.

Storing the token is the caller's job:

| Way | Call |
|---|---|
| a file the deck keeps current | `fromTokenFile(cfg, path)`, or `userClient(cfg, token, Options{tokenFile: path})` |
| your own store | `token(c)` after the calls, and save its `refreshToken` |

The file is written by `oauth.save`: owner-only (0600), replaced atomically.
When a user disconnects your app, delete their token (Spotify's terms ask for
it).

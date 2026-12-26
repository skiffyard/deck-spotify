<!-- SPDX-License-Identifier: LGPL-3.0-only -->
<!-- SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev> -->

# @skiffyard/spotify

A Web API client for Spotify™ in Jennifer: catalog search and lookups, the
signed-in user's library and playlists, and remote control of their player.
Metadata and control only: the deck never streams, downloads or stores audio.

| Guide | Covers |
|---|---|
| [Signing in](signing-in.md) | `appConfig`, `userConfig`, `authorize`, PKCE, the clients, token storage |
| [Catalog](catalog.md) | search, tracks, albums, artists, markets |
| [Library and playlists](library.md) | `me`, saved items, `/me/library`, playlists and their items |
| [Player](player.md) | playback state, devices, queue, commands, Premium |
| [A local app](local-app.md) | behind a home router: sign-in without a public address, servers without a browser, polling |
| [Errors and limits](errors.md) | `SpotifyError` and its reasons, rate limits, quota, caps, `call` |
| [Cheatsheet](cheatsheet.md) | every export |
| [Design](design.md) | Spotify's terms, the tier, decisions, security, testing |

## Conventions

Snippets assume these imports:

```jennifer
use io;

import "oauth.j" as oauth;
import "@skiffyard/spotify/" as spotify;
```

The trailing slash resolves to the entry module.

```jennifer
def c as spotify.Client init spotify.appClient(spotify.appConfig($id, $secret));
for (def t in spotify.searchTracks($c, "artist:Carly Rae Jepsen", 5)) {
    io.printf("%s  %s\n", $t.name, $t.externalUrl);
}
```

## Requirements

| Needs | Notes |
|---|---|
| Jennifer 0.31.0 or newer, default binary | capability `net`; not `jennifer-tiny` |
| an app in Spotify's Developer Dashboard | its client id ([how to get one](signing-in.md#getting-a-client-id)); the secret only for `appConfig` |
| Spotify Premium | for the app owner (Personal tier), and for every player call |

## Your app and Spotify's terms

The deck is a library. The app you register in the Developer Dashboard is
yours, and it must follow Spotify's
[Developer Terms](https://developer.spotify.com/terms),
[Developer Policy](https://developer.spotify.com/policy) and
[Design and Branding Guidelines](https://developer.spotify.com/documentation/design)
itself:

| Rule | What it means for your app |
|---|---|
| Naming | the app's name must not include "Spotify" or sound like it; "for Spotify" is fine |
| No endorsement | nothing may suggest Spotify made, sponsors or endorses it |
| Attribution | Spotify metadata and cover art are shown with a link back (`externalUrl`) |
| No storing | no persistent copies, databases or compilations of Spotify content |
| No AI | no training, fine-tuning or feeding of AI or machine-learning models with Spotify content |
| No agents | no agent or assistant, AI or otherwise, that operates Spotify (Policy III.3) |
| No scraping | no crawling or scraping, by hand or automated |
| Personal tier | the owner and up to five added users, personal and non-commercial use |
| Disconnect | a working way for users to disconnect, and their data and tokens deleted on it |

## Trademarks

Spotify™ is a trademark of Spotify AB. Other product and company names may be
trademarks of their respective owners. They are used only to identify the
products this deck works with. This deck is an independent project, not
affiliated with, sponsored or endorsed by Spotify AB, and it makes no
warranty or representation on Spotify's behalf.

# @skiffyard/spotify

[![test](https://github.com/skiffyard/deck-spotify/actions/workflows/test.yml/badge.svg)](https://github.com/skiffyard/deck-spotify/actions/workflows/test.yml)
[![Documentation](https://img.shields.io/badge/docs-github%20pages-blue)](https://skiffyard.github.io/deck-spotify/)
[![release](https://img.shields.io/github/v/release/skiffyard/deck-spotify)](https://github.com/skiffyard/deck-spotify/releases/latest)

A Web API client for Spotify™ in [Jennifer](https://jennifer-lang.dev/)
programs: catalog search and lookups, the signed-in user's library and
playlists, and remote control of their player. Sign-in through the core
`oauth` module (client credentials, or authorization code with PKCE and
refresh-token rotation), typed errors, `429` backoff with a wait budget, caps
and deadlines on every request. Metadata and control only: never audio.

**[Documentation](https://skiffyard.github.io/deck-spotify/)**

## Install

```sh
jvc add @skiffyard/spotify
```

This vendors the deck to `vendor/skiffyard/spotify/`. Without `jvc`, unpack
the `src/` subtree of a release archive (`skiffyard-spotify-<version>.tar.gz`)
there.

## Usage

```jennifer
import "oauth.j" as oauth;
import "@skiffyard/spotify/" as spotify;

def cfg as oauth.Config init spotify.userConfig($clientId, ["user-read-playback-state"]);
def c as spotify.Client init spotify.fromTokenFile($cfg, "spotify-token.json");
def p as spotify.Playback init spotify.playback($c);
if ($p.active) {
    io.printf("%s on %s\n", $p.item.name, $p.device.name);
}
```

`examples/signin.j` signs a user in and writes the token file. A program behind
a home router needs no public address: see
[A local app](https://skiffyard.github.io/deck-spotify/local-app.html).

## Requirements

| Needs | Notes |
|---|---|
| Jennifer 0.31.0 or newer, default binary | capability `net`; not `jennifer-tiny` |
| an app in Spotify's Developer Dashboard | Personal tier: the owner with Premium plus up to five users |
| Spotify Premium | for every player call |

The deck covers the endpoints Spotify serves to Personal apps; see
[Design](docs/design.md).

## Your app and Spotify's terms

The app you register with Spotify is yours, and it must follow Spotify's
[Developer Terms](https://developer.spotify.com/terms),
[Developer Policy](https://developer.spotify.com/policy) and
[Design and Branding Guidelines](https://developer.spotify.com/documentation/design):
its name must not include "Spotify" (saying it is "for Spotify" is fine), it
must not suggest Spotify endorses it, and it shows Spotify data with a link
back. The terms forbid storing or compiling Spotify content, training or
feeding AI models with it, building an agent or assistant on it, and
scraping. This deck offers none of that and its examples suggest none.

## Development

```sh
tools/check-all.sh                 # the full gate, as CI runs it
jennifer test src/spotify_test.j   # the test overlay (a fake Web API)
tools/check-docs.sh                # docs against the code
tools/pack.sh dist                 # build the release archive
```

## Licence

LGPL-3.0-only, see [LICENSE](LICENSE). Copyright (C) 2026 mplx &lt;mplx@jennifer-lang.dev&gt;.

`tools/check-headers.sh` checks every source file's SPDX header against
`deck.toml`.

## Trademarks

Spotify™ is a trademark of Spotify AB. Other product and company names may be
trademarks of their respective owners. They are used only to identify the
products this deck works with. This deck is an independent project, not
affiliated with, sponsored or endorsed by Spotify AB, and it makes no
warranty or representation on Spotify's behalf.

<!-- SPDX-License-Identifier: LGPL-3.0-only -->
<!-- SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev> -->

# Catalog

Search and lookups in Spotify's™ catalog. Any token reaches them, the
application's own too.

## Search

```jennifer
for (def t in spotify.searchTracks($c, "artist:Carly Rae Jepsen year:2017", 20)) {
    io.printf("%s - %s\n", $t.artists[0].name, $t.name);
}
```

| Function | Returns |
|---|---|
| `searchTracks(c, query, most)` | `list of Track` |
| `searchAlbums(c, query, most)` | `list of Album` |
| `searchArtists(c, query, most)` | `list of Artist` |
| `searchPlaylists(c, query, most)` | `list of Playlist` |

The query takes Spotify's field filters (`artist:`, `album:`, `track:`,
`year:`, `isrc:`, `genre:`). Spotify serves at most `SEARCH_PAGE` (10)
results per request and `SEARCH_MAX` (1000) in all; the deck follows the
pages up to `most` and refuses a `most` over 1000, or a query that is empty,
longer than 250 characters or holds control characters. Spotify sends some
playlist results as null; they are left out.

## Lookups

| Function | Takes | Returns |
|---|---|---|
| `track(c, id)` | a track id | `Track` |
| `tracks(c, ids)` | 1 to 50 ids | `list of Track` |
| `album(c, id)` | an album id | `Album` |
| `albums(c, ids)` | 1 to 20 ids | `list of Album` |
| `albumTracks(c, id, most)` | an album id | `list of Track` |
| `artist(c, id)` | an artist id | `Artist` |
| `artists(c, ids)` | 1 to 50 ids | `list of Artist` |
| `artistAlbums(c, id, groups, most)` | an artist id, `ALBUM_GROUPS` | `list of Album` |

An id is 22 letters and digits, checked before the request. `uriOf` and
`idOf` convert between ids and URIs (`spotify:track:<id>`). A "get several"
lookup leaves out an id Spotify does not know.

```jennifer
def a as spotify.Album init spotify.album($c, "4aawyAB9vmqN3uQ7FjRGTy");
io.printf("%s (%s), %d tracks\n", $a.name, $a.releaseDate, $a.totalTracks);
```

## Markets

`Options{market: "AT"}` sends the market with catalog, library and playlist
requests, so `isPlayable` and track relinking follow that country;
`Options{market: "from_token"}` uses the signed-in user's:

```jennifer
def c as spotify.Client init spotify.appClient($cfg, spotify.Options{market: "AT"});
```

## Showing the data

Spotify's terms ask that metadata and cover art be shown with a link back to
the item on Spotify, and only with it: every object carries `externalUrl`
for that. Do not keep the data beyond what the app needs at the moment.

## Not offered

Spotify closed these to apps of its Personal tier, so the deck has no
function for them: recommendations, audio features and analysis, related
artists, an artist's top tracks, `/browse` (new releases, categories,
featured playlists) and `/markets`.

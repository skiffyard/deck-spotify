<!-- SPDX-License-Identifier: LGPL-3.0-only -->
<!-- SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev> -->

# Library and playlists

The signed-in user's profile, saved items and playlists on Spotify™. Every
call needs a user token; the scope each needs is in the
[cheatsheet](cheatsheet.md#library).

## The user

```jennifer
def u as spotify.User init spotify.me($c);
io.printf("%s (%s)\n", $u.displayName, $u.id);
```

Personal apps receive no e-mail address, country, product or follower count,
so `User` has none. `accountId` is Spotify's stable, pseudonymous id, the one
to link accounts with.

## Saved items

```jennifer
for (def s in spotify.savedTracks($c, 50)) {
    io.printf("%s  %s\n", $s.addedAt, $s.track.name);
}
spotify.saveToLibrary($c, ["spotify:album:4aawyAB9vmqN3uQ7FjRGTy"]);
def saved as list of bool init spotify.inLibrary($c, ["spotify:album:4aawyAB9vmqN3uQ7FjRGTy"]);
```

| Function | Does |
|---|---|
| `savedTracks(c, most)` | saved tracks, newest first |
| `savedAlbums(c, most)` | saved albums, newest first |
| `saveToLibrary(c, uris)` | save tracks, albums, episodes, shows, audiobooks; follow artists, users, playlists |
| `removeFromLibrary(c, uris)` | the reverse |
| `inLibrary(c, uris)` | one `bool` per URI |

The last three take 1 to `LIBRARY_BATCH` (40) Spotify URIs of any of
`URI_KINDS`, through `/me/library`, which replaced the per-kind endpoints in
2026.

## Playlists

```jennifer
def p as spotify.Playlist init spotify.createPlaylist($c, "Road trip", "", false);
def snap as string init spotify.addItems($c, $p.id,
    ["spotify:track:11dFghVXANMlKmJXsNCbNl"], -1);
for (def it in spotify.playlistItems($c, $p.id, 0)) {
    io.printf("%s %s\n", $it.track.kind, $it.track.name);
}
spotify.removeItems($c, $p.id, ["spotify:track:11dFghVXANMlKmJXsNCbNl"], $snap);
```

| Function | Does |
|---|---|
| `myPlaylists(c, most)` | the playlists the user owns or follows |
| `playlist(c, id)` | one playlist, without its items |
| `playlistItems(c, id, most)` | its tracks and episodes, in order |
| `createPlaylist(c, name, description, public)` | a new playlist of the user's (`POST /me/playlists`) |
| `addItems(c, id, uris, position)` | add 1 to 100 track or episode URIs at `position`, -1 to append |
| `removeItems(c, id, uris, snapshotId)` | remove every occurrence; `snapshotId` `""` for the current version |

A playlist entry whose item is no longer available has `track.kind` `""`.
A local file has `isLocal` true and no id. Spotify's own editorial and
algorithmic playlists answer 404 (`not-found`) to Personal apps, and other
users' playlist lists are not served.

`addItems` and `removeItems` are sent once: a 5xx may mean the change was
made, so the deck does not repeat it. Read the playlist again before trying.

## Paging

A listing follows Spotify's `next` links. `most` > 0 stops after that many
items and asks for no more than needed; `most` 0 reads everything, up to
`Options.maxItems` (`MAX_ITEMS`, 10000), past which the call is kind
`"limit"`. A `next` link that leaves the API base URL is refused: the token
only goes there.

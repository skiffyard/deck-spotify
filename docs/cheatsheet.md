<!-- SPDX-License-Identifier: LGPL-3.0-only -->
<!-- SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev> -->

# spotify cheatsheet

Every export of `@skiffyard/spotify`, a client for the Spotify™ Web API.
Guides are listed in [the introduction](index.md).

```jennifer
import "@skiffyard/spotify/" as spotify;
```

A `c` argument is a `Client`, `cfg` an `oauth.Config`. A `most` of 0 means
every item, up to `Options.maxItems`. A `deviceId` of `""` is the active
device. Every failure is a `SpotifyError` (kind `"spotify"`), except a cap
(kind `"limit"`), a deadline or a wait past the budget (`"timeout"`), a reply
cut short (`"closed"`), a socket failure (`net.NetError`, `"net"`) and a
token endpoint's refusal (`oauth.OAuthError`, `"oauth"`). See
[Errors](errors.md). The Scope column names what a user token needs.

## Settings and transport

| Constant | Value | Meaning |
|---|---|---|
| `ERROR_KIND` | `"spotify"` | the kind of every `SpotifyError` |
| `API_URL` | `"https://api.spotify.com/v1"` | the Web API base URL |
| `ACCOUNTS_URL` | `"https://accounts.spotify.com"` | the authorization page and token endpoint |
| `REPLY_LIMIT` | `4194304` | largest reply read (4 MiB) |
| `TIMEOUT_MS` | `30000` | idle timeout of each read |
| `REQUEST_TIMEOUT_MS` | `60000` | deadline of one request |
| `MAX_ATTEMPTS` | `5` | attempts of one request |
| `MAX_WAIT_MS` | `60000` | most one request waits between attempts in all |
| `BACKOFF_MS` | `1000` | first wait when Spotify names none, doubled up to 30 s |
| `MAX_ITEMS` | `10000` | most items a listing of everything collects |
| `MAX_PAGES` | `1000` | most pages one listing follows |

| Function | Returns | Does |
|---|---|---|
| `token(c)` | `oauth.Token` | the current token, as last renewed, to store yourself |
| `call(c, method, route, body)` | `json.Value` | any endpoint: `GET` `POST` `PUT` `DELETE`, a route under the base URL, a JSON body or `""` |

### `Options`

The optional last argument of `appClient`, `userClient` and
`fromTokenFile`: name only the fields you change,
`spotify.Options{market: "AT"}`.

| Field | Default | Meaning |
|---|---|---|
| `apiUrl as string` | `API_URL` | the Web API base URL (a test server, a proxy); https, http only on this machine; `""` is the default |
| `market as string` | `""` | the market sent with catalog, library and playlist requests: `AT`, `from_token` or `""` for none |
| `tokenFile as string` | `""` | where every renewed token is saved; `""` for nowhere |
| `timeoutMs as int` | `TIMEOUT_MS` | idle timeout of each read |
| `requestTimeoutMs as int` | `REQUEST_TIMEOUT_MS` | deadline of each request |
| `replyLimit as int` | `REPLY_LIMIT` | largest reply |
| `maxItems as int` | `MAX_ITEMS` | most items with `most` 0 |
| `maxAttempts as int` | `MAX_ATTEMPTS` | attempts of one request, 1 for none again |
| `maxWaitMs as int` | `MAX_WAIT_MS` | wait budget of one request |
| `backoffMs as int` | `BACKOFF_MS` | first wait without a Retry-After |
| `tlsOptions as net.TLSOptions` | `net.TLSOptions{}` | certificate checking for the Web API; token requests use `oauth.Config.tlsOptions` |

A cap or deadline of 0 is its default too, `math.MAX_INT` lifts it, a
negative one is refused; so is a bad URL or market, before any request.

### `Client`

| Field | Meaning |
|---|---|
| `apiUrl as string` | the Web API base URL, from `Options.apiUrl` |
| `config as oauth.Config` | the OAuth2 settings, for renewing the token |
| `appOnly as bool` | whether the token is the application's own |
| `tokens as kv.Store` | the current token, shared by copies |
| `tokenFile as string` | where a renewed token is saved; `""` for nowhere |
| `market as string` | the market sent with requests; `""` for none (a copy may change it: it shares the token) |
| `options as Options` | timeouts, caps and retries |

### `SpotifyError`

| Field | Meaning |
|---|---|
| `kind as string` | always `"spotify"` |
| `message as string` | `spotify: <request>: HTTP <status>: <detail>`, or what went wrong |
| `reason as string` | `input` `reply` `bad-request` `auth` `forbidden` `premium` `no-device` `not-found` `rate-limited` `quota` `refused` |
| `status as int` | the HTTP status; 0 when no reply was refused |
| `detail as string` | Spotify's `error.message`, an echoed credential, token or secret `[redacted]`, cut to 300 printable ASCII characters; `""` for none |
| `apiReason as string` | Spotify's `error.reason` (`QUOTA_EXCEEDED`, ...), cut to 80 printable ASCII characters; `""` for none |
| `retryAfter as int` | milliseconds Spotify asked to wait; 0 for none |

## Signing in

| Constant | Value | Meaning |
|---|---|---|
| `SCOPES` | `["ugc-image-upload", "user-read-playback-state", "user-modify-playback-state", "user-read-currently-playing", "playlist-read-private", "playlist-read-collaborative", "playlist-modify-private", "playlist-modify-public", "user-follow-modify", "user-follow-read", "user-read-playback-position", "user-top-read", "user-read-recently-played", "user-library-modify", "user-library-read", "user-read-email", "user-read-private"]` | the scopes a sign-in may ask for |

| Function | Returns | Does |
|---|---|---|
| `appConfig(clientId, clientSecret)` | `oauth.Config` | settings for the application's own token (client credentials) |
| `userConfig(clientId, scopes)` | `oauth.Config` | settings for a user's sign-in (authorization code with PKCE, no secret) |
| `configAt(accountsUrl, clientId, clientSecret, scopes)` | `oauth.Config` | the same on another accounts service |
| `isValidRedirect(redirectUri)` | `bool` | https; http on `127.0.0.1` / `[::1]` with a port 1 to 65535; an app scheme (`my-app-login://callback`); never `localhost` |
| `authorize(cfg, redirectUri)` | `oauth.AuthRequest` | start a sign-in: the URL to open, the PKCE verifier and `state` |
| `exchangeCode(cfg, req, code)` | `oauth.Token` | the user's token for the code the redirect brought |
| `appClient(cfg, opts?)` | `Client` | a client on the application's token (catalog only) |
| `userClient(cfg, token, opts?)` | `Client` | a client on a user's token |
| `fromTokenFile(cfg, path, opts?)` | `Client` | a user client on a file from `oauth.save`, renewed tokens saved back to `path` |

## Ids and items

| Constant | Value | Meaning |
|---|---|---|
| `URI_KINDS` | `["track", "album", "artist", "playlist", "episode", "show", "audiobook", "user"]` | the kinds a Spotify URI names |

| Function | Returns | Does |
|---|---|---|
| `isValidId(id)` | `bool` | 22 letters and digits |
| `isValidUri(uri)` | `bool` | `spotify:<kind>:<id>` of one of `URI_KINDS` |
| `uriOf(kind, id)` | `string` | `spotify:<kind>:<id>`, checked |
| `idOf(uri)` | `string` | the id in a URI, checked |

### `Image`

| Field | Meaning |
|---|---|
| `url as string` | where it is |
| `width as int` | pixels; 0 when unknown |
| `height as int` | pixels; 0 when unknown |

### `Artist`

| Field | Meaning |
|---|---|
| `id as string` | the id |
| `name as string` | the name |
| `uri as string` | the URI |
| `genres as list of string` | genres; `[]` on a simplified artist |
| `images as list of Image` | pictures, widest first |
| `externalUrl as string` | the page on Spotify, the link back |

### `Album`

| Field | Meaning |
|---|---|
| `id as string` | the id |
| `name as string` | the name |
| `uri as string` | the URI |
| `albumType as string` | `album`, `single` or `compilation` |
| `releaseDate as string` | `YYYY`, `YYYY-MM` or `YYYY-MM-DD` |
| `totalTracks as int` | number of tracks |
| `label as string` | the label; `""` on a simplified album |
| `artists as list of Artist` | its artists, simplified |
| `images as list of Image` | the cover, widest first |
| `externalUrl as string` | the page on Spotify |

### `Track`

| Field | Meaning |
|---|---|
| `kind as string` | `track` or `episode` |
| `id as string` | the id; `""` for a local file |
| `name as string` | the name |
| `uri as string` | the URI |
| `durationMs as int` | length in ms |
| `explicit as bool` | explicit content |
| `trackNumber as int` | number on its disc; 0 for an episode |
| `discNumber as int` | its disc; 0 for an episode |
| `isPlayable as bool` | plays in the market (true when Spotify does not say) |
| `isLocal as bool` | a local file in a playlist |
| `album as Album` | its album; zero for an episode |
| `artists as list of Artist` | its artists; `[]` for an episode |
| `externalUrl as string` | the page on Spotify |

### `Playlist`

| Field | Meaning |
|---|---|
| `id as string` | the id |
| `name as string` | the name |
| `uri as string` | the URI |
| `description as string` | the description |
| `ownerId as string` | the owner's user id |
| `ownerName as string` | the owner's display name |
| `public as bool` | shows on the owner's profile |
| `collaborative as bool` | others may change it |
| `snapshotId as string` | the version, for `removeItems` |
| `totalItems as int` | how many items |
| `images as list of Image` | the cover |
| `externalUrl as string` | the page on Spotify |

### `PlaylistItem`

| Field | Meaning |
|---|---|
| `addedAt as string` | when it was added; `""` for old playlists |
| `addedBy as string` | who added it; `""` when unknown |
| `isLocal as bool` | a local file |
| `track as Track` | the track or episode; `kind` `""` when no longer available |

### `SavedTrack`

| Field | Meaning |
|---|---|
| `addedAt as string` | when it was saved |
| `track as Track` | the track |

### `SavedAlbum`

| Field | Meaning |
|---|---|
| `addedAt as string` | when it was saved |
| `album as Album` | the album |

### `User`

| Field | Meaning |
|---|---|
| `id as string` | the user id |
| `accountId as string` | the stable pseudonymous account id; `""` when absent |
| `displayName as string` | the display name |
| `uri as string` | the URI |
| `images as list of Image` | the profile picture |
| `externalUrl as string` | the profile's page on Spotify |

## Catalog

Any token: an application's or a user's.

| Constant | Value | Meaning |
|---|---|---|
| `SEARCH_PAGE` | `10` | largest `limit` of one search request |
| `SEARCH_MAX` | `1000` | most results one search reaches |
| `MAX_QUERY` | `250` | longest query |
| `ALBUM_GROUPS` | `["album", "single", "appears_on", "compilation"]` | the groups `artistAlbums` takes |

| Function | Returns | Does |
|---|---|---|
| `searchTracks(c, query, most)` | `list of Track` | search tracks; `most` up to `SEARCH_MAX`, 0 for all |
| `searchAlbums(c, query, most)` | `list of Album` | search albums |
| `searchArtists(c, query, most)` | `list of Artist` | search artists |
| `searchPlaylists(c, query, most)` | `list of Playlist` | search playlists; null results left out |
| `track(c, id)` | `Track` | one track |
| `tracks(c, ids)` | `list of Track` | 1 to 50 tracks |
| `album(c, id)` | `Album` | one album |
| `albums(c, ids)` | `list of Album` | 1 to 20 albums |
| `albumTracks(c, id, most)` | `list of Track` | an album's tracks |
| `artist(c, id)` | `Artist` | one artist |
| `artists(c, ids)` | `list of Artist` | 1 to 50 artists |
| `artistAlbums(c, id, groups, most)` | `list of Album` | an artist's albums; `groups` from `ALBUM_GROUPS`, `[]` for all |

## Library

A user token.

| Constant | Value | Meaning |
|---|---|---|
| `LIBRARY_BATCH` | `40` | most URIs of one `/me/library` request |

| Function | Returns | Scope | Does |
|---|---|---|---|
| `me(c)` | `User` | none | the signed-in user |
| `savedTracks(c, most)` | `list of SavedTrack` | `user-library-read` | saved tracks, newest first |
| `savedAlbums(c, most)` | `list of SavedAlbum` | `user-library-read` | saved albums, newest first |
| `saveToLibrary(c, uris)` | `null` | `user-library-modify`, `user-follow-modify`, `playlist-modify-public` | save (follow) items of any kind |
| `removeFromLibrary(c, uris)` | `null` | as `saveToLibrary` | remove (unfollow) them |
| `inLibrary(c, uris)` | `list of bool` | `user-library-read`, `user-follow-read`, `playlist-read-private` | whether each is saved |

## Playlists

| Constant | Value | Meaning |
|---|---|---|
| `PLAYLIST_BATCH` | `100` | most URIs of one add or remove |
| `MAX_PLAYLIST_NAME` | `100` | longest name |
| `MAX_DESCRIPTION` | `300` | longest description |

| Function | Returns | Scope | Does |
|---|---|---|---|
| `myPlaylists(c, most)` | `list of Playlist` | `playlist-read-private`, `playlist-read-collaborative` | the user's playlists |
| `playlist(c, id)` | `Playlist` | `playlist-read-private` for a private one | one playlist |
| `playlistItems(c, id, most)` | `list of PlaylistItem` | as `playlist` | its tracks and episodes |
| `createPlaylist(c, name, description, public)` | `Playlist` | `playlist-modify-public` or `-private` | a new playlist of the user's |
| `addItems(c, id, uris, position)` | `string` | as `createPlaylist` | add tracks or episodes, -1 to append; the new snapshot id |
| `removeItems(c, id, uris, snapshotId)` | `string` | as `createPlaylist` | remove every occurrence; the new snapshot id |

## Player

A user token and Premium; scope `user-read-playback-state` to read,
`user-modify-playback-state` to control. A 403 is reason `premium`, a 404
reason `no-device`.

| Constant | Value | Meaning |
|---|---|---|
| `REPEAT_MODES` | `["track", "context", "off"]` | the modes `setRepeat` takes |

| Function | Returns | Does |
|---|---|---|
| `playback(c)` | `Playback` | device, item, progress, shuffle, repeat; `active` false when nothing plays |
| `nowPlaying(c)` | `Playback` | the item only (also `user-read-currently-playing`) |
| `devices(c)` | `list of Device` | the devices |
| `queue(c)` | `list of Track` | what plays next |
| `recentlyPlayed(c, most)` | `list of Played` | the last 50 plays at most (`user-read-recently-played`) |
| `play(c, deviceId)` | `null` | resume |
| `playUris(c, deviceId, uris)` | `null` | play 1 to 100 tracks or episodes |
| `playContext(c, deviceId, contextUri, position)` | `null` | play an album, playlist, artist or show from item `position` |
| `pause(c, deviceId)` | `null` | pause |
| `skipToNext(c, deviceId)` | `null` | next item |
| `skipToPrevious(c, deviceId)` | `null` | previous item |
| `seekTo(c, positionMs, deviceId)` | `null` | jump to a position |
| `setVolume(c, percent, deviceId)` | `null` | volume 0 to 100 |
| `setShuffle(c, on, deviceId)` | `null` | shuffle on or off |
| `setRepeat(c, mode, deviceId)` | `null` | one of `REPEAT_MODES` |
| `addToQueue(c, uri, deviceId)` | `null` | queue a track or episode |
| `transfer(c, deviceId, startPlaying)` | `null` | move playback to a device |

### `Device`

| Field | Meaning |
|---|---|
| `id as string` | the device id; `""` when withheld |
| `name as string` | its name |
| `type as string` | `computer`, `smartphone`, `speaker`, ... (lower case) |
| `isActive as bool` | the current device |
| `isPrivateSession as bool` | in a private session |
| `isRestricted as bool` | refuses Web API commands |
| `volumePercent as int` | 0 to 100; -1 when unknown |
| `supportsVolume as bool` | `setVolume` works |

### `Playback`

| Field | Meaning |
|---|---|
| `active as bool` | a device plays or is paused; false: the rest is zero |
| `isPlaying as bool` | plays now |
| `progressMs as int` | position in the item |
| `timestamp as int` | when Spotify took the state, Unix ms |
| `device as Device` | the device; zero from `nowPlaying` |
| `shuffle as bool` | shuffle on |
| `repeat as string` | `off`, `track` or `context`; `""` from `nowPlaying` |
| `contextUri as string` | what it plays from; `""` for none |
| `kind as string` | `track`, `episode`, `ad` or `unknown` |
| `item as Track` | the item; `kind` `""` for an ad or nothing |

### `Played`

| Field | Meaning |
|---|---|
| `playedAt as string` | when |
| `track as Track` | the track |
| `contextUri as string` | what it played from; `""` for none |

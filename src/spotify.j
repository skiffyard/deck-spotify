# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0
# pragma-jennifer-capability: net

/**
 * A Web API client for Spotify: catalog search and lookups, the signed-in
 * user's library and playlists, and remote control of their player.
 * Metadata and control only: it never streams or stores audio. Not
 * affiliated with, sponsored or endorsed by Spotify.
 *
 * A `Client` holds an OAuth2 token from the core `oauth` module: an
 * application's (`appConfig`, `appClient`: the client credentials grant,
 * catalog only), or a user's (`userConfig`, `authorize`, then
 * `oauth.exchangeCode`: the authorization code grant with PKCE), refreshed
 * when it expires, a rotated refresh token replacing the old one. Only the
 * endpoints Spotify serves to apps of its Personal tier are covered; `call`
 * reaches any other.
 *
 * Every failure the deck reports is a `SpotifyError` (kind "spotify", with a
 * `reason`, the HTTP `status` and Spotify's own error fields), except: a
 * reached cap is kind "limit"; a deadline, or a rate limit asking for longer
 * than the wait budget, "timeout"; a reply cut short "closed"; a socket
 * failure the interpreter's `net.NetError` (kind "net"); a token endpoint's
 * refusal `oauth.OAuthError` (kind "oauth").
 *
 * | topic | covers |
 * | --- | --- |
 * | `core` | `Client`, `Options`, `SpotifyError`, `token`, `call` |
 * | `auth` | `SCOPES`, `appConfig`, `userConfig`, `configAt`, `isValidRedirect`, `authorize`, `exchangeCode`, the clients |
 * | `model` | ids and URIs, `Track`, `Album`, `Artist`, `Playlist`, `User`, ... |
 * | `catalog` | `searchTracks`, `track`, `tracks`, `album`, `albumTracks`, `artist`, `artistAlbums`, ... |
 * | `library` | `me`, `savedTracks`, `savedAlbums`, `saveToLibrary`, `removeFromLibrary`, `inLibrary` |
 * | `playlists` | `myPlaylists`, `playlist`, `playlistItems`, `createPlaylist`, `addItems`, `removeItems` |
 * | `player` | `playback`, `nowPlaying`, `devices`, `queue`, `recentlyPlayed`, `play`, `pause`, ... |
 *
 * @module spotify
 * @see https://developer.spotify.com/documentation/web-api
 * @example
 *   def c as spotify.Client init spotify.appClient(spotify.appConfig($id, $secret));
 *   for (def t in spotify.searchTracks($c, "artist:Lorde", 5)) {
 *       io.printf("%s  %s\n", $t.name, $t.externalUrl);
 *   }
 */
use channel;
use convert;
use encoding;
use json;
use kv;
use lists;
use maps;
use math;
use net;
use regex;
use strings;
use task;
use time;
import "http.j" as http;
import "oauth.j" as oauth;
import "uri.j" as uri;

include "topics/core.j";
include "topics/auth.j";
include "topics/model.j";
include "topics/catalog.j";
include "topics/library.j";
include "topics/playlists.j";
include "topics/player.j";

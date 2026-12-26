#!/usr/bin/env -S jennifer run
# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

/**
 * Create a private playlist from the user's ten most recently saved tracks.
 * Needs the token from signin.j.
 *
 *   SPOTIFY_CLIENT_ID=... jennifer run examples/playlist.j
 */
use io;
use os;

import "oauth.j" as oauth;
import "../src/spotify.j" as spotify;

def cfg as oauth.Config init spotify.userConfig(os.getEnv("SPOTIFY_CLIENT_ID"), []);
def c as spotify.Client init spotify.fromTokenFile($cfg, "spotify-token.json");
def uris as list of string init [];
for (def s in spotify.savedTracks($c, 10)) {
    $uris[] = $s.track.uri;
}
if (len($uris) == 0) {
    io.printf("no saved tracks\n");
    exit 0;
}
def p as spotify.Playlist init spotify.createPlaylist($c, "Recently saved", "", false);
spotify.addItems($c, $p.id, $uris, -1);
io.printf("%s: %s\n", $p.name, $p.externalUrl);

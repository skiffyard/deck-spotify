#!/usr/bin/env -S jennifer run
# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

/**
 * Search the catalog with the application's own token (client credentials)
 * and print each track with its link back to Spotify.
 *
 *   SPOTIFY_CLIENT_ID=... SPOTIFY_CLIENT_SECRET=... jennifer run examples/search.j "query"
 *
 * Run it on a machine you control: the client secret never goes into a
 * program others run.
 */
use io;
use os;
use strings;

import "oauth.j" as oauth;
import "../src/spotify.j" as spotify;

def args as list of string init os.ARGS[1..];
def query as string init "artist:Carly Rae Jepsen";
if (len($args) > 0) {
    $query = strings.join($args, " ");
}
def cfg as oauth.Config init spotify.appConfig(
    os.getEnv("SPOTIFY_CLIENT_ID"),
    os.getEnv("SPOTIFY_CLIENT_SECRET"));
def c as spotify.Client init spotify.appClient($cfg, spotify.Options{market: "AT"});
for (def t in spotify.searchTracks($c, $query, 10)) {
    io.printf("%s - %s\n  %s\n", $t.artists[0].name, $t.name, $t.externalUrl);
}

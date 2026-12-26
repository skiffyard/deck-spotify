#!/usr/bin/env -S jennifer run
# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

/**
 * Show what plays, then pause or resume it: a remote control. Needs the
 * token from signin.j and a Premium account.
 *
 *   SPOTIFY_CLIENT_ID=... jennifer run examples/player.j [pause|play|next]
 */
use io;
use os;

import "oauth.j" as oauth;
import "../src/spotify.j" as spotify;

def cfg as oauth.Config init spotify.userConfig(os.getEnv("SPOTIFY_CLIENT_ID"), []);
def c as spotify.Client init spotify.fromTokenFile($cfg, "spotify-token.json");
def p as spotify.Playback init spotify.playback($c);
if (not $p.active) {
    io.printf("nothing plays; start Spotify on a device first\n");
    exit 0;
}
io.printf("%s on %s (%s)\n", $p.item.name, $p.device.name, $p.item.externalUrl);
def args as list of string init os.ARGS[1..];
try {
    if (len($args) > 0 and $args[0] == "pause") {
        spotify.pause($c, "");
    } elseif (len($args) > 0 and $args[0] == "play") {
        spotify.play($c, "");
    } elseif (len($args) > 0 and $args[0] == "next") {
        spotify.skipToNext($c, "");
    }
} catch (e) {
    if ($e.kind == "spotify" and $e.reason == "premium") {
        io.eprintf("Spotify refused: the player needs Premium\n");
        exit 1;
    }
    throw $e;
}

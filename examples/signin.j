#!/usr/bin/env -S jennifer run
# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

/**
 * Sign a user in (authorization code with PKCE) and save the token to an
 * owner-only file for the other examples.
 *
 *   SPOTIFY_CLIENT_ID=... jennifer run examples/signin.j
 *
 * Register `http://127.0.0.1:8000/callback` as a redirect URI of the app in
 * the Developer Dashboard first. No client secret is needed.
 */
use httpd;
use io;
use os;

import "oauth.j" as oauth;
import "../src/spotify.j" as spotify;

def cfg as oauth.Config init spotify.userConfig(
    os.getEnv("SPOTIFY_CLIENT_ID"),
    [
        "user-read-playback-state",
        "user-modify-playback-state",
        "user-library-read",
        "playlist-read-private",
        "playlist-modify-private"
    ]);
def srv as httpd.Server init httpd.listen("127.0.0.1:8000");
def req as oauth.AuthRequest init spotify.authorize($cfg, "http://127.0.0.1:8000/callback");
io.printf("open this in your browser:\n%s\n", $req.url);
def tok as oauth.Token init spotify.exchangeCode($cfg, $req, oauth.awaitCode($req, $srv));
httpd.shutdown($srv);
oauth.save("spotify-token.json", $tok);
def c as spotify.Client init spotify.userClient($cfg, $tok);
io.printf("signed in as %s; token in spotify-token.json\n", spotify.me($c).displayName);

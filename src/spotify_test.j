# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

/**
 * White-box tests: jennifer test src/spotify_test.j (from the deck root)
 *
 * No test needs an account or the network. Requests go to a fake Web API
 * and accounts service (`httpd` on a loopback port, in a spawned task) that
 * answers canned replies in order and hands back what it received. The
 * replies are built from the Web API reference's samples and schemas, not
 * recorded. The fake and the replies live in `topics/fixtures/`, inside
 * src/, because jvc runs the overlays from a copy of src/ alone. The topic
 * overlays are fragments spliced in here, not standalone suites.
 */
use fs;
use hash;
use httpd;
use os;
use testing;

include "topics/core_test.j";
include "topics/auth_test.j";
include "topics/model_test.j";
include "topics/catalog_test.j";
include "topics/library_test.j";
include "topics/playlists_test.j";
include "topics/player_test.j";

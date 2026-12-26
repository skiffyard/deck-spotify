# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

# spotify - replies built from the Web API reference's response samples and
# object schemas (developer.spotify.com, Personal tier, read 2026-12-23): the
# ids, names and values of its examples, cut to the fields Personal apps
# receive. No account was available, so none is a live recording. Spliced
# into spotify_test.j via include.

/** An artist, simplified (Get Track sample). */
def const ARTIST_REF as string init '{"external_urls":{"spotify":' +
    '"https://open.spotify.com/artist/6sFIWsNpZYqfjUpaCgueju"},' +
    '"href":"https://api.spotify.com/v1/artists/6sFIWsNpZYqfjUpaCgueju",' +
    '"id":"6sFIWsNpZYqfjUpaCgueju","name":"Carly Rae Jepsen","type":"artist",' +
    '"uri":"spotify:artist:6sFIWsNpZYqfjUpaCgueju"}';

/** An album, simplified. */
def const ALBUM_REF as string init '{"album_type":"single","total_tracks":1,' +
    '"available_markets":["AT","DE"],"external_urls":{"spotify":' +
    '"https://open.spotify.com/album/0tGPJ0bkWOUmH7MEOR77qc"},' +
    '"href":"https://api.spotify.com/v1/albums/0tGPJ0bkWOUmH7MEOR77qc",' +
    '"id":"0tGPJ0bkWOUmH7MEOR77qc","images":[{"url":' +
    '"https://i.scdn.co/image/ab67616d0000b273a0d8b8bf8aa4f0b6b8f7c0d1","height":640,' +
    '"width":640},{"url":"https://i.scdn.co/image/ab67616d00001e02a0d8b8bf8aa4f0b6b8f7c0d1",' +
    '"height":300,"width":300}],"name":"Cut To The Feeling","release_date":"2017-05-26",' +
    '"release_date_precision":"day","type":"album",' +
    '"uri":"spotify:album:0tGPJ0bkWOUmH7MEOR77qc","artists":[' + ARTIST_REF + ']}';

/** A track (Get Track sample), without `popularity`. */
def const TRACK as string init '{"album":' + ALBUM_REF + ',"artists":[' + ARTIST_REF + '],' +
    '"available_markets":["AT","DE"],"disc_number":1,"duration_ms":207959,"explicit":false,' +
    '"external_ids":{"isrc":"USUM71703861"},"external_urls":{"spotify":' +
    '"https://open.spotify.com/track/11dFghVXANMlKmJXsNCbNl"},' +
    '"href":"https://api.spotify.com/v1/tracks/11dFghVXANMlKmJXsNCbNl",' +
    '"id":"11dFghVXANMlKmJXsNCbNl","is_playable":true,"name":"Cut To The Feeling",' +
    '"track_number":1,"type":"track","uri":"spotify:track:11dFghVXANMlKmJXsNCbNl",' +
    '"is_local":false}';

/** An episode, as a playlist or the queue holds one. */
def const EPISODE as string init '{"audio_preview_url":null,"description":"A show.",' +
    '"duration_ms":1686230,"explicit":false,"external_urls":{"spotify":' +
    '"https://open.spotify.com/episode/512ojhOuo1ktJprKbVcKyQ"},' +
    '"href":"https://api.spotify.com/v1/episodes/512ojhOuo1ktJprKbVcKyQ",' +
    '"id":"512ojhOuo1ktJprKbVcKyQ","images":[],"is_playable":true,"name":"Starting Your Own ' +
    'Podcast: Tips, Tricks, and Advice From Anchor Creators","release_date":"1981-12-15",' +
    '"type":"episode","uri":"spotify:episode:512ojhOuo1ktJprKbVcKyQ"}';

/** An album (Get Album sample), with `label`. */
def const ALBUM as string init '{"album_type":"compilation","total_tracks":18,' +
    '"external_urls":{"spotify":"https://open.spotify.com/album/4aawyAB9vmqN3uQ7FjRGTy"},' +
    '"id":"4aawyAB9vmqN3uQ7FjRGTy","images":[{"url":' +
    '"https://i.scdn.co/image/ab67616d0000b2732c5b24ecfa39523a75c993c4","height":640,' +
    '"width":640}],"name":"Global Warming","release_date":"2012-11-16",' +
    '"release_date_precision":"day","type":"album","uri":"spotify:album:4aawyAB9vmqN3uQ7FjRGTy",' +
    '"artists":[{"external_urls":{"spotify":' +
    '"https://open.spotify.com/artist/0TnOYISbd1XYRBk9myaseg"},"id":"0TnOYISbd1XYRBk9myaseg",' +
    '"name":"Pitbull","type":"artist","uri":"spotify:artist:0TnOYISbd1XYRBk9myaseg"}],' +
    '"label":"Mr.305/Polo Grounds Music/RCA Records","album_group":"album"}';

/** An artist (Get Artist sample), without `followers` and `popularity`. */
def const ARTIST as string init '{"external_urls":{"spotify":' +
    '"https://open.spotify.com/artist/0TnOYISbd1XYRBk9myaseg"},' +
    '"genres":["dance pop","miami hip hop","pop"],' +
    '"href":"https://api.spotify.com/v1/artists/0TnOYISbd1XYRBk9myaseg",' +
    '"id":"0TnOYISbd1XYRBk9myaseg","images":[{"url":' +
    '"https://i.scdn.co/image/ab6761610000e5eb4051627b19277613e0e62a34","height":640,' +
    '"width":640}],"name":"Pitbull","type":"artist","uri":"spotify:artist:0TnOYISbd1XYRBk9myaseg"}';

/** The current user (Get Current User's Profile), without email, country and product. */
def const USER as string init '{"display_name":"JM Wizzler","external_urls":{"spotify":' +
    '"https://open.spotify.com/user/wizzler"},"href":"https://api.spotify.com/v1/users/wizzler",' +
    '"id":"wizzler","images":[{"url":"https://i.scdn.co/image/ab6775700000ee85","height":300,' +
    '"width":300}],"type":"user","uri":"spotify:user:wizzler",' +
    '"account_id":"a1b2c3d4e5f60718293a4b5c6d7e8f90"}';

/** A playlist, simplified (Get Current User's Playlists), its count under `items`. */
def const PLAYLIST as string init '{"collaborative":false,"description":' +
    '"A playlist for testing pourposes","external_urls":{"spotify":' +
    '"https://open.spotify.com/playlist/3cEYpjA9oz9GiPac4AsH4n"},' +
    '"href":"https://api.spotify.com/v1/playlists/3cEYpjA9oz9GiPac4AsH4n",' +
    '"id":"3cEYpjA9oz9GiPac4AsH4n","images":[],"name":"Spotify Web API Testing playlist",' +
    '"owner":{"display_name":"JMPerez²","external_urls":{"spotify":' +
    '"https://open.spotify.com/user/jmperezperez"},"id":"jmperezperez","type":"user",' +
    '"uri":"spotify:user:jmperezperez"},"public":true,"snapshot_id":' +
    '"MTgsZWFmNmZiNTIzYTg4ODM0OGQzZWQzOGI4NTdkNTJlMjU0OWFkYTUxMA==",' +
    '"items":{"href":"https://api.spotify.com/v1/playlists/3cEYpjA9oz9GiPac4AsH4n/items",' +
    '"total":5},"type":"playlist","uri":"spotify:playlist:3cEYpjA9oz9GiPac4AsH4n"}';

/** A device (Get Available Devices sample). */
def const DEVICE as string init '{"id":"5fbb3ba6aa454b5534c4ba43a8c7e8e45a63ad0e",' +
    '"is_active":true,"is_private_session":false,"is_restricted":false,' +
    '"name":"Kitchen speaker","type":"Speaker","volume_percent":59,"supports_volume":true}';

/** A playback state (Get Playback State sample). */
def const PLAYBACK as string init '{"device":' + DEVICE + ',"repeat_state":"off",' +
    '"shuffle_state":false,"context":{"type":"album","external_urls":{"spotify":' +
    '"https://open.spotify.com/album/0tGPJ0bkWOUmH7MEOR77qc"},' +
    '"uri":"spotify:album:0tGPJ0bkWOUmH7MEOR77qc"},"timestamp":1735000000000,' +
    '"progress_ms":44272,"is_playing":true,"item":' + TRACK + ',' +
    '"currently_playing_type":"track","actions":{"interrupting_playback":false}}';

/** The quota error of the July 2026 changelog. */
def const QUOTA as string init
    '{"error":{"status":429,"message":"Too many requests","reason":"QUOTA_EXCEEDED"}}';

/**
 * A paging object around items.
 *
 * @param items {list of string} the item objects
 * @param next {string} the next page's URL; "" for none (null)
 * @param total {int} the total
 * @return {string} the JSON
 */
func paged(items as list of string, next as string, total as int) {
    def n as string init "null";
    if ($next != "") {
        $n = '"' + $next + '"';
    }
    return '{"href":"https://api.spotify.com/v1/x","limit":' + convert.toString(len($items)) +
        ',"next":' + $n + ',"offset":0,"previous":null,"total":' + convert.toString($total) +
        ',"items":[' + strings.join($items, ",") + ']}';
}

/**
 * A playlist entry (Get Playlist Items sample) around an item object.
 *
 * @param item {string} the track or episode object, or `null`
 * @return {string} the JSON
 */
func entry(item as string) {
    return '{"added_at":"2026-01-05T12:00:00Z","added_by":{"external_urls":{"spotify":' +
        '"https://open.spotify.com/user/jmperezperez"},"id":"jmperezperez","type":"user",' +
        '"uri":"spotify:user:jmperezperez"},"is_local":false,"primary_color":null,' +
        '"item":' + $item + '}';
}

/**
 * A playlist entry holding a local file, in the full shape of a playlist
 * track object: per the reference's "Local Files" rules, `is_local` is true,
 * the track's `id` and `href` and its album's and artists' ids, hrefs and
 * URIs are `null`, `album.images` is empty and the URI is `spotify:local:`.
 */
def const LOCAL_ITEM as string init '{"added_at":"2026-03-01T10:00:00Z","added_by":' +
    '{"external_urls":{"spotify":"https://open.spotify.com/user/wizzler"},' +
    '"href":"https://api.spotify.com/v1/users/wizzler","id":"wizzler","type":"user",' +
    '"uri":"spotify:user:wizzler"},"is_local":true,"primary_color":null,"item":{' +
    '"album":{"album_type":null,"artists":[],"available_markets":[],"external_urls":{},' +
    '"href":null,"id":null,"images":[],"name":"Demo Tapes","release_date":null,' +
    '"release_date_precision":null,"type":"album","uri":null},' +
    '"artists":[{"external_urls":{},"href":null,"id":null,"name":"Garage Band",' +
    '"type":"artist","uri":null}],"available_markets":[],"disc_number":0,' +
    '"duration_ms":214000,"explicit":false,"external_ids":{},"external_urls":{},' +
    '"href":null,"id":null,"is_local":true,"name":"First Take","popularity":0,' +
    '"preview_url":null,"track_number":0,"type":"track",' +
    '"uri":"spotify:local:Garage+Band:Demo+Tapes:First+Take:214"},' +
    '"video_thumbnail":{"url":null}}';

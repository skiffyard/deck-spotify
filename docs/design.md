# Design

## Scope

A thin client for the Spotify™ Web API: a token step, a generic `call`, and
typed calls for catalog search and lookups, the user's library and
playlists, and the player (state and commands). Metadata and control only.

Not in scope:

- **Audio.** No streaming, downloading or caching of audio, no preview
  clips, no Web Playback SDK. The scopes `streaming` and
  `app-remote-control` are refused.
- **Endpoints closed to Personal apps** (see below), and Business-tier
  extras.
- **Shows, episodes and audiobooks as their own lookups.** Episodes appear
  where a list holds them (playlists, the queue, the player); the rest is
  reachable through `call`.
- **Changing playlist details, cover uploads, reordering**: `call`.
- **Storage.** The deck keeps nothing but the token, and only where the
  caller says.

## Spotify's terms and API (read 2026-12-23)

| Source | URL | Read for |
|---|---|---|
| Developer Terms, last updated 2026-12-08 | https://developer.spotify.com/terms | naming, storage, AI, credentials |
| Developer Policy, effective 2027-01-07 | https://developer.spotify.com/policy | naming, AI, agents, commercial use |
| Design and Branding Guidelines | https://developer.spotify.com/documentation/design | naming, attribution |
| Updates to Spotify for Developers, 2026-12-08 | https://developer.spotify.com/blog/2026-12-08-updates-to-spotify-for-developers | tiers |
| Web API changes, December 2026 | https://developer.spotify.com/documentation/web-api/references/changes/december-2026 | restored endpoints and fields |
| Access tiers | https://developer.spotify.com/personal/documentation/web-api/concepts/access-tiers | Personal tier limits |
| February 2026 migration guide | https://developer.spotify.com/documentation/web-api/tutorials/february-2026-migration-guide | renamed and removed endpoints, search limit, removed fields |
| Web API quota updates, 2026-07-23 | https://developer.spotify.com/blog/2026-07-23-web-api-quota-updates | `QUOTA_EXCEEDED` |
| Changes to the Web API, 2024-11-27 | https://developer.spotify.com/blog/2024-11-27-changes-to-the-web-api | closed endpoints |
| OAuth migration reminder, 2025-10-14 | https://developer.spotify.com/blog/2025-10-14-reminder-oauth-migration-27-nov-2025 | implicit grant, redirect URIs |
| Redirect URIs | https://developer.spotify.com/documentation/web-api/concepts/redirect_uri | redirect rules |
| Apps | https://developer.spotify.com/documentation/web-api/concepts/apps | registering an app, client ID and secret |
| PKCE, refreshing tokens, client credentials | https://developer.spotify.com/documentation/web-api/tutorials/code-pkce-flow, `.../refreshing-tokens`, `.../client-credentials-flow` | the grants, rotation |
| Rate limits and quotas | https://developer.spotify.com/documentation/web-api/concepts/rate-limits | 429, `Retry-After`, quota |
| Scopes | https://developer.spotify.com/documentation/web-api/concepts/scopes | scope per endpoint |
| Personal reference index and pages | https://developer.spotify.com/personal/documentation/web-api/reference | the endpoints implemented, their parameters |

What they say, as far as the deck is concerned:

| Topic | Finding | Deck |
|---|---|---|
| Naming | the guidelines: "The app name should not include 'Spotify'"; "for Spotify" is acceptable. Terms IV.2.3.2 and VII.1.3 bar Spotify Marks in the name of a company, service or SDA; the Policy (VI.2) a name beginning with "Spot" | the rules address apps, services and SDAs; the maintainer kept the library's name, as established libraries do, with the description in the "for Spotify" form and a disclaimer. The docs tell users their own app must follow the naming rules |
| Endorsement | no implied partnership, sponsorship or endorsement; disclaim implied warranties on Spotify's behalf | README and index say the deck is independent and not endorsed |
| Storage | no persistent copies, databases or compilations of Spotify content; delete when no longer needed | nothing is kept but the token |
| AI | no training, fine-tuning or feeding of AI or ML models; no agent or assistant (Policy III.3) | not offered or suggested; examples are a search, a sign-in, a remote and a playlist |
| Scraping | no crawling or scraping | every call is one documented endpoint |
| Attribution | metadata and cover art shown with a link back | `externalUrl` on every object |
| Credentials | no client secret in distributed code or public repositories | secret only for `appConfig`; PKCE needs none |
| Disconnect | delete content and tokens on disconnection | token storage is the caller's, documented |
| Tiers | Personal (former development mode): owner with Premium plus up to five users, personal non-commercial use. Business: registered businesses, verified | Personal only |
| Grants | implicit grant removed 2025-11-27; PKCE: S256, verifier 43 to 128 characters, no secret; client credentials: no refresh token | core `oauth` grants |
| Rotation | a refresh may return a new refresh token; the old one stops working | the new one replaces the old in the shared store and file |
| Redirect URIs | https; http only on `127.0.0.1` / `[::1]` with a port; `localhost` refused; app schemes allowed | `isValidRedirect` |
| Rate limits | 429 with `Retry-After` in seconds; no published window. A quota overage is a 429 with `reason` `QUOTA_EXCEEDED` and a long wait; Spotify advises not to retry it | backoff with a wait budget; `quota` thrown at once |
| Player | Premium required; 403 means not Premium, 404 no active device; the reason strings are no longer listed | reasons by status on player routes |
| Search | `limit` 1 to 10, `offset` + `limit` at most 1000, query at most 250 characters | `SEARCH_PAGE`, `SEARCH_MAX`, `MAX_QUERY` enforced before sending |
| Artist's albums | `limit` 1 to 10, where the other listings take 50 or 100 | pages of 10 |

Each line was read from the page named; the quotes went through a
summarising fetch, so check the page itself before relying on its wording.

### Personal tier endpoints

Implemented, as the Personal reference lists them:

| Area | Endpoints |
|---|---|
| Catalog | `GET /search`, `/tracks/{id}`, `/tracks`, `/albums/{id}`, `/albums`, `/albums/{id}/tracks`, `/artists/{id}`, `/artists`, `/artists/{id}/albums` |
| Library | `GET /me`, `/me/tracks`, `/me/albums`; `PUT`, `DELETE /me/library`; `GET /me/library/contains` |
| Playlists | `GET /me/playlists`, `POST /me/playlists`; `GET /playlists/{id}`; `GET`, `POST`, `DELETE /playlists/{id}/items` |
| Player | `GET`, `PUT /me/player`; `GET /me/player/devices`, `/currently-playing`, `/queue`, `/recently-played`; `PUT /me/player/play`, `/pause`, `/seek`, `/repeat`, `/volume`, `/shuffle`; `POST /me/player/next`, `/previous`, `/queue` |

Left out as closed to Personal apps: recommendations and genre seeds, audio
features and analysis, related artists, artist top tracks, `/browse/*`,
`/markets`, `GET /users/{id}` and `/users/{id}/playlists`, `POST
/users/{id}/playlists`, the per-kind save, remove and contains endpoints
(`/me/tracks` and the like, `/me/following`, `/playlists/{id}/followers`),
and `/playlists/{id}/tracks`. The "get several" lookups were removed in
February 2026 and restored in December 2026; they are in.

Fields Personal apps no longer receive (`popularity`, artist `followers`,
the user's `email`, `country`, `product`, `explicit_content`) are not read,
so no decoder needs them. The renamed playlist fields are read under their
new names first (`items`, `items.item`) and the old ones (`tracks`,
`track`) after, as Spotify still sends both.

## Decisions

- **Core `oauth`, no `[decks]`.** PKCE and refresh-token rotation are in the
  core `oauth` module (`authorize`, `exchangeCode`, `refresh` keeping the
  old refresh token only when the reply has none). `@deckyard/oauthext`
  holds Google and Microsoft presets only; the Spotify endpoints are two
  URLs in `configAt`. Same as `@deckyard/onedrive`.
- **App schemes without a dot.** Spotify takes `my-app-login://callback`; core
  `oauth` follows RFC 8252 and wants a scheme named like a reverse domain, in
  `authorize` and `exchangeCode` both. For such a URI `authorize` puts it into
  a request core `oauth` built for a stand-in, and `exchangeCode` sends the
  token request itself. Every other URI goes through core.
- **Client credentials in the form body.** Core `oauth` sends `client_id`
  and `client_secret` in the body (RFC 6749 allows it); Spotify's tutorials
  show a Basic header. Not tried against the live service.
- **The token in a `kv.Store`.** Copies of a client share it, so a renewal
  through one (and a rotated refresh token) is seen by all.
- **One renewal at a time.** A renewal runs inside `kv.update` on that
  store, so it holds the store's lock while it asks the token endpoint. A
  task that found the same token expired (or refused with 401) waits there,
  then sees the token changed and uses the new one instead of refreshing: a
  refresh token is never sent twice, which a rotating service would refuse
  with `invalid_grant`. Other tasks' requests wait for the renewal too,
  which they need anyway.
- **The token file is written under the same lock**, so it never falls behind
  the store. When the save fails, the new token still goes into the store (the
  old refresh token may be spent) and the call throws reason `token-file`
  naming the path: a stale file means a new sign-in at the next start. A token
  file belongs to one process; two would spend each other's refresh token.
- **Options on the client, not builders.** `appClient`, `userClient` and
  `fromTokenFile` take an optional last `Options` (the API URL, market,
  token file, timeouts, caps, retries), checked before anything is sent.
  Its fields declare their defaults; a cap of 0 still means its default.
- **Local files.** A playlist entry with `is_local` has a track, album and
  artists whose ids are `null` (the reference's "Local Files"); those read
  as `""`. Any other track missing an id is a malformed reply.
- **Typed reasons by status.** A player route's 403 is `premium` and 404
  `no-device`, as the player tutorial documents; elsewhere `forbidden` and
  `not-found`. Spotify's `error.reason` string is kept in `apiReason` but
  decides nothing except `QUOTA_EXCEEDED`.
- **Retries only when safe.** A 429 is repeated for any method (not
  processed); a 5xx only for GET; a request that never left for any method;
  nothing after a reply started. A quota 429 never.
- **A wait budget, not only attempts.** A Retry-After past `maxWaitMs` ends
  the call with kind `"timeout"` at once, so a quota-like wait never hangs a
  program. A `Retry-After` that is not whole seconds ends the retries: the
  deck does not guess a shorter wait than the one asked for.
- **Paging by `most`.** `most` > 0 is a request for that many and never an
  error; `most` 0 is all, and more than `maxItems` is kind `"limit"`. The
  page size shrinks to `most` when fewer are wanted. A page without items
  but with a `next` link is a malformed reply (it would loop).
- **Strict input.** Ids (22 base-62 characters), URIs, markets, scopes,
  device ids, volume, positions, search queries and batch sizes are checked
  before anything is sent; batches over Spotify's limits are refused, not
  split, so a failed half never goes unnoticed.
- **One struct per object.** `Track` also holds episodes (`kind`), so a
  playlist, the queue and the player return one type. There an object without
  `type` is a malformed reply; where the endpoint returns tracks only it is a
  track.

## Errors

`SpotifyError` (kind `"spotify"`, `message`, `reason`, `status`, `detail`,
`apiReason`, `retryAfter`) for every failure the deck reports itself, with
the reasons in [Errors and limits](errors.md). `"limit"`, `"timeout"`,
`"closed"`, `"net"`, `"cancelled"` and `oauth.OAuthError` pass on; a limit,
timeout or closed caught from `http` keeps its kind with the request named.

## Security and limits

| Limit | Value |
|---|---|
| reply | `REPLY_LIMIT` 4 MiB |
| idle read / whole request | 30 s / 60 s |
| attempts / wait budget | 5 / 60 s |
| items / pages per listing | 10000 / 1000 |
| search | 10 per page, 1000 in all, 250-character query |

- **Token storage is the caller's.** The deck holds the token in memory and
  writes it only to a file the caller names (`oauth.save`: 0600, atomic
  replace). Deleting it when a user disconnects is the caller's duty under
  Spotify's terms.
- **Secrets never in errors or logs.** Messages name the method and route
  (path and query: ids, search text), never a token, secret, code or
  verifier; the deck logs nothing. Text from Spotify (`detail`,
  `apiReason`, the messages that carry them) is cut and stripped to
  printable ASCII; a refused URL is shown with its user name and password
  as `***`; `detail` also has an echoed `Bearer` / `Basic`
  credential, the client's tokens and its client secret replaced by
  `[redacted]` before it is cut. The token endpoint's errors are `oauth.OAuthError`,
  which carry Spotify's code and description, not the request.
- **The token goes only to the API base.** The base URL must be https
  (http only on loopback), and a `next` link outside it is refused.
- **Client secret.** Only `appConfig` takes one; user sign-in is a public
  client with PKCE.

## Testing and validation

`jennifer test src/spotify_test.j` runs offline: a fake Web API and
accounts service (`httpd` on loopback, in a task) answers canned replies in
order and records the method, path, query, Authorization header, content
type and body of each request. Covered: request shapes of every endpoint,
paging (next links, `most`, the `maxItems` limit, foreign and empty-page
links), 401 renewal and its single retry, refresh-token rotation over two
refreshes and into the token file, a token file that cannot be written, two tasks renewing one client's token
against a fake that refuses a rotated refresh token (one refresh), a
renewal finding its stale token already replaced, client credentials renewal, 429 with and
without Retry-After, a Retry-After too long or unreadable, the wait budget, attempts running out, the quota 429,
GET-only 5xx retries, a connection refused before sending, the request
deadline and reply cap, player 403 and 404, PKCE (the URL's challenge
against SHA-256 of the verifier, checked on the RFC 7636 appendix B vector),
redirect rules (ports 1 to 65535), a refusal echoing a bearer token, the
client secret, terminal escapes and 5000 bytes, a playlist holding a local
file, and the decoders on replies without the removed fields.

The replies are built from the Web API reference's response samples and
object schemas (`src/topics/fixtures/docs_test.j`), not recorded: no account
was available. The deck has not been run against the live service.

## Known limitations and open questions

- Client credentials in the body rather than a Basic header: untested live.
- The `Retry-After` HTTP-date form is not read, and stops the retries; Spotify
  sends seconds.
- 403 on a player route also covers a missing scope and a restricted
  device; Spotify's answer does not tell them apart by status.
- Shows, episodes and audiobooks have no typed lookups.

## Dependencies on the interpreter

Floor `>=0.31.0`, default binary (capability `net`): the optional last
parameter (`opts? as Options`) and struct field defaults, and func literals
for `kv.update`. 0.31.0 is not tagged yet, so the deck is published only
after it is; until then CI runs on the `jennifer:dev` image. It uses the
bundled `http` (`sendBytes` with `Options`), `oauth` (PKCE, refresh, `save`,
`load`) and `uri` modules, `kv` (`update`), and `task` (`waitTimeout`) and
`httpd` in the tests.

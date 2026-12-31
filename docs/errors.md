# Errors and limits

Every failure the deck reports itself is a `SpotifyError`, kind `"spotify"`;
its fields are safe to read once the kind matches. The generic kinds pass on.

| Kind | When |
|---|---|
| `"spotify"` | a refused input, a refusal from Spotify™, a malformed reply |
| `"limit"` | a reply over `replyLimit`, a listing over `maxItems` or `MAX_PAGES` |
| `"timeout"` | a request past its deadline, or a 429 asking for more than the wait budget |
| `"closed"` | a reply cut short |
| `"net"` | `net.NetError`: refused, reset, DNS, TLS |
| `"oauth"` | `oauth.OAuthError`: the token endpoint refused (`invalid_client`, `invalid_grant`, ...) |
| `"cancelled"` | the calling task was cancelled |

## Reasons

| `reason` | `status` | When |
|---|---|---|
| `input` | 0 | the caller's input was refused before anything was sent |
| `reply` | 0 | Spotify's reply is not what the endpoint documents |
| `bad-request` | 400 | Spotify refused the request |
| `auth` | 401 | the token is not accepted, after one renewal; or expired with no refresh token |
| `forbidden` | 403 | outside the player: a missing scope, or a user not added to a Personal app |
| `premium` | 403 | a player request: no Premium, a missing scope, or a device refusing commands |
| `no-device` | 404 | a player request with no active device |
| `not-found` | 404 | no such item, or one Personal apps are not served |
| `rate-limited` | 429 | still rate-limited after `maxAttempts` |
| `quota` | 429 | the developer account's quota (`QUOTA_EXCEEDED`); not tried again |
| `refused` | other | any other status, a 5xx among them |
| `token-file` | 0 | a renewed token could not be saved to `tokenFile`, which the message names |

`detail` is Spotify's `error.message` (the accounts service's `error` and
`error_description`), cleaned: an echoed `Bearer` or `Basic` credential,
the client's tokens and its client secret become `[redacted]`, then it is
cut to 300 characters of printable ASCII (anything else `?`). `apiReason` is
its `error.reason`, cut to 80 printable ASCII characters. `retryAfter` is
its `Retry-After` in milliseconds, 0 when it sent none or not whole seconds.

After `token-file` the client goes on with the renewed token, but the file
holds one Spotify may have replaced: save `spotify.token(c)` elsewhere, or
the user has to sign in again at the next start.

```jennifer
try {
    spotify.searchTracks($c, "artist:Lorde", 10);
} catch (e) {
    if ($e.kind == "spotify" and $e.reason == "quota") {
        io.eprintf("quota spent; Spotify asks to wait %d s\n", $e.retryAfter // 1000);
    } else {
        throw $e;
    }
}
```

## Retries

| Answer | Tried again |
|---|---|
| 429 | yes, any method: Spotify did not process it. After `Retry-After` seconds, else after `backoffMs`, doubled each time |
| 429, or a 5xx to a GET, with a `Retry-After` that is not whole seconds | no: the deck does not guess a shorter wait |
| 429 with `QUOTA_EXCEEDED` | never: reason `quota` at once |
| 500, 502, 503, 504 | a GET only |
| a request that never left (`net.NetError` with `sent` false) | yes, any method |
| 401 | once, after renewing the token |
| anything else | no |

A request makes at most `maxAttempts` (5) attempts and waits at most
`maxWaitMs` (60 s) between them in all. A Retry-After that would pass the
budget ends the call at once with kind `"timeout"`, without sleeping.

## Caps and deadlines

| Setting | Default |
|---|---|
| `timeoutMs` | 30 s idle per read |
| `requestTimeoutMs` | 60 s per attempt at a request; at most 9223372036854 ms, or `math.MAX_INT` for none |
| `replyLimit` | 4 MiB per reply |
| `maxItems` | 10000 items per listing |
| `MAX_PAGES` | 1000 pages per listing |

```jennifer
def c as spotify.Client init spotify.appClient($cfg,
    spotify.Options{maxWaitMs: 10000, maxItems: 50000});
```

## Other endpoints

`call(c, method, route, body)` reaches an endpoint the deck has no function
for, with the same token handling, retries and errors, and returns the
decoded JSON:

```jennifer
def top as json.Value init spotify.call($c, "GET", "/me/top/artists?limit=5", "");
```

Spotify closes some endpoints to Personal apps; `call` does not make them
work.

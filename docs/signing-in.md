# Signing in

Every request carries an OAuth2 token from Spotify's™ accounts service. The
grants are the core `oauth` module's; the deck builds its settings, checks
the redirect URI and keeps the token fresh.

| Token | Settings | Client | Reaches |
|---|---|---|---|
| the application's own (client credentials) | `appConfig(clientId, clientSecret)` | `appClient(cfg)` | the catalog only |
| a user's (authorization code with PKCE) | `userConfig(clientId, scopes)` | `userClient(cfg, token)`, `fromTokenFile(cfg, path)` | catalog, library, playlists, player |

The implicit grant is gone (Spotify removed it on 27 November 2025); the deck
offers no way to it.

## Getting a client ID

Both kinds of token need an app registered with Spotify. Its client ID is the
`clientId` of `userConfig` and `appConfig`.

1. Sign in to the [Developer Dashboard](https://developer.spotify.com/dashboard)
   with the Spotify account that will own the app. The Web API needs that
   account to have Premium.
2. Choose **Create app** and enter an app name and a description. Users see
   both when they sign in. Spotify's guidelines do not allow "Spotify" in the
   app name.
3. Add a redirect URI: `http://127.0.0.1:8000/callback` for the example below.
   The form wants one even if you only use the application's own token.
4. Accept the Developer Terms of Service and the Design Guidelines, then
   choose **Save**.
5. Copy the **Client ID** from the app's page. **View client secret** shows the
   secret, which only `appConfig` needs.

A new app is on the Personal tier: besides the owner, up to five Spotify users
can use it, once you add them under **User Management**.

The client ID is not a secret; it is part of every sign-in URL. If the client
secret gets out, replace it with **Rotate client secret**.

## The application's token

```jennifer
def c as spotify.Client init spotify.appClient(spotify.appConfig($id, $secret));
def t as spotify.Track init spotify.track($c, "11dFghVXANMlKmJXsNCbNl");
```

The client secret stays on a machine you control: never in a program others
run, never in a public repository. An expired application token is acquired
again; it has no refresh token.

## A user's sign-in

```jennifer
use httpd;

def cfg as oauth.Config init spotify.userConfig($id,
    ["user-read-playback-state", "user-modify-playback-state"]);
def srv as httpd.Server init httpd.listen("127.0.0.1:8000");
def req as oauth.AuthRequest init spotify.authorize($cfg, "http://127.0.0.1:8000/callback");
io.printf("open %s\n", $req.url);
def tok as oauth.Token init spotify.exchangeCode($cfg, $req, oauth.awaitCode($req, $srv));
httpd.shutdown($srv);
def c as spotify.Client init spotify.userClient($cfg, $tok);
```

`authorize` makes a fresh PKCE verifier (S256) and `state` for each sign-in.
The code exchange sends the verifier and no secret. A program that receives
the redirect elsewhere, such as an app opened through its own scheme, reads the
code with `oauth.codeFromRedirect`. Use the deck's `exchangeCode`:
`oauth.exchangeCode` refuses a scheme without a dot, such as `my-app-login`.
For a server without a browser see [A local app](local-app.md).

| Redirect URI | Accepted |
|---|---|
| `https://example.org/callback` | yes |
| `http://127.0.0.1:8000/callback`, `http://[::1]:8000/callback` | yes: loopback literal with a port |
| `my-app-login://callback` | yes: a scheme of your own, for a mobile or desktop app |
| `com.example.app:/callback` | yes: a single `/` needs a scheme named like a reverse domain |
| `my-app-login:/callback` | no: `://` and a name, or a reverse domain |
| `http://localhost:8000/callback` | no: Spotify refuses `localhost` |
| `http://127.0.0.1/callback` | no: a loopback URI needs a port |
| `http://example.org/callback` | no: plain http off the loopback |

`isValidRedirect` answers the same rules; `authorize` refuses a URI that
fails them (reason `input`) before anything is sent. The URI must also be
registered for the app in the Developer Dashboard.

## Scopes

Ask for what the program uses, nothing more. `userConfig` refuses a scope not
in `SCOPES`; `streaming` and `app-remote-control` are left out, since the deck
plays no audio.

| Feature | Scopes |
|---|---|
| `me` | none |
| saved tracks and albums, `inLibrary` | `user-library-read` (and `user-follow-read`, `playlist-read-private` for those kinds) |
| `saveToLibrary`, `removeFromLibrary` | `user-library-modify`, `user-follow-modify` (artists, users), `playlist-modify-public` (playlists) |
| private and collaborative playlists | `playlist-read-private`, `playlist-read-collaborative` |
| creating and changing playlists | `playlist-modify-public`, `playlist-modify-private` |
| player state, devices, queue | `user-read-playback-state` (`nowPlaying` also `user-read-currently-playing`) |
| player commands | `user-modify-playback-state` |
| `recentlyPlayed` | `user-read-recently-played` |

## Keeping the token

A user token lasts an hour. The client refreshes it when it has expired, and
once more when Spotify answers 401. Spotify may hand out a new refresh token
with a refresh; the old one then stops working, so the client keeps the new
one, and copies of the client share it.

Storing the token is the caller's job:

| Way | Call |
|---|---|
| a file the deck keeps current | `fromTokenFile(cfg, path)`, or `userClient(cfg, token, Options{tokenFile: path})` |
| your own store | `token(c)` after the calls, and save its `refreshToken` |

The file is written by `oauth.save`: owner-only (0600), replaced atomically.
It belongs to one process: two on the same file spend each other's refresh
token. A renewal that cannot be saved throws reason `token-file`; see
[Errors and limits](errors.md#reasons).

When a user disconnects your app, delete their token (Spotify's terms ask for
it).

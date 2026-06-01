# Gymdesk CEO Weekly Dashboard — Private Hosting

Private, always-on hosting for the Gymdesk CEO Weekly KPI dashboard
(`index.html`). The site is gated behind Google sign-in and is viewable **only
by `@fiveelms.com` Google accounts**. The data is confidential and is never
publicly accessible — the URL itself is not a secret; access requires a
successful `@fiveelms.com` Google login.

- **Live URL:** <https://gymdesk-alex-weekly-updates-production.up.railway.app>
- **Host:** Railway — workspace `reededwards92`, project `harmonious-hope`,
  service `Gymdesk-Alex-weekly-updates`, environment `production`,
  deployed from the GitHub repo `reededwards92/Gymdesk-Alex-weekly-updates`
  (branch `main`, auto-deploy on push).
- **Auth:** [oauth2-proxy](https://oauth2-proxy.github.io/oauth2-proxy/) → Google
  OAuth. **Access is enforced by `--email-domain=fiveelms.com`** — only
  `@fiveelms.com` users get past the proxy.

## How it works

```
Browser ──HTTPS──> Railway edge ──HTTP──> oauth2-proxy (this container, :8080)
                                              │
                                              ├─ not signed in?            → redirect to Google
                                              ├─ signed in, not @fiveelms? → denied (proxy rejects)
                                              └─ signed in & @fiveelms.com → serve /app/site/index.html
```

There is **no application code**. A single container runs `oauth2-proxy`, which
both authenticates the request and serves the static `index.html` from a
`file://` upstream (`file:///app/site/#/`, mapped to `/`). Chart.js is loaded by
the browser from the public jsDelivr CDN (the only external dependency).

## Repo contents

| File | Purpose |
|------|---------|
| `index.html` | The dashboard. **Auto-regenerated weekly — do not edit by hand.** |
| `Dockerfile` | Builds the oauth2-proxy image and copies `index.html` in. |
| `railway.json` | Tells Railway to build with the Dockerfile. |
| `publish.bat` | `git add/commit/push` helper → triggers a Railway redeploy. |
| `.dockerignore` / `.gitignore` / `.gitattributes` | Build hygiene; keep secrets out; force LF line endings. |
| `README.md` | This file. |

## Railway environment variables

Set in **Railway → service → Variables**. Read automatically by oauth2-proxy.
**Never commit the secrets to git.**

| Variable | Value |
|----------|-------|
| `PORT` | `8080` — the port the container listens on (Railway routes the domain here) |
| `OAUTH2_PROXY_CLIENT_ID` | Google OAuth client ID |
| `OAUTH2_PROXY_CLIENT_SECRET` | Google OAuth client secret (`GOCSPX-…`) |
| `OAUTH2_PROXY_COOKIE_SECRET` | A 32-byte random string, base64 (standard or URL-safe) |
| `OAUTH2_PROXY_REDIRECT_URL` | `https://gymdesk-alex-weekly-updates-production.up.railway.app/oauth2/callback` |

All other settings (`provider=google`, `email-domain=fiveelms.com`, the static
upstream, `reverse-proxy`, `cookie-secure`, `skip-provider-button`, and the
`$PORT` bind) are baked into the `Dockerfile` and are **not** secret.

Generate a cookie secret (Windows PowerShell):

```powershell
$b = New-Object byte[] 32
[System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($b)
[Convert]::ToBase64String($b)
```

## Google Cloud OAuth client (one time — already done)

The OAuth client lives in the Google Cloud project **"Gymdesk-Alex-Weekly-Dashboard"**.

1. **APIs & Services → Credentials → OAuth client ID**, type **Web application**.
2. **Authorized redirect URI** (must match `OAUTH2_PROXY_REDIRECT_URL` exactly):
   `https://gymdesk-alex-weekly-updates-production.up.railway.app/oauth2/callback`
3. **OAuth consent screen / Audience:** User type **External**, Publishing status
   **In production**. Scopes are basic (`email`, `profile`) — non-sensitive, so no
   Google app verification is required.

> **Why External, not Internal?** This project happens to sit under a personal
> Google org (`reededwards92-org`), not `fiveelms.com`. "Internal" would have
> restricted sign-in to that personal org and blocked `@fiveelms.com` users
> (`Error 403: org_internal`). With **External + In production**, Google
> authenticates any account and **oauth2-proxy's `--email-domain=fiveelms.com`
> does the actual restriction** — only `@fiveelms.com` users can view the
> dashboard. (See "Notes & options" for how to move the client to a
> fiveelms.com-owned project if company ownership / Internal is ever wanted.)

## How to update the dashboard

The weekly job regenerates `index.html` in this folder. To publish:

```bat
publish.bat
```

…or manually:

```bash
git add -A
git commit -m "Weekly Gymdesk dashboard update"
git push
```

Railway is connected to this repo and **redeploys automatically on every push**
to `main`. No other steps.

## Local smoke test (optional)

```bash
docker build -t gymdesk-dash .
docker run --rm -p 8080:8080 \
  -e PORT=8080 \
  -e OAUTH2_PROXY_CLIENT_ID=... \
  -e OAUTH2_PROXY_CLIENT_SECRET=... \
  -e OAUTH2_PROXY_COOKIE_SECRET=... \
  -e OAUTH2_PROXY_REDIRECT_URL=http://localhost:8080/oauth2/callback \
  gymdesk-dash
# then open http://localhost:8080  (add that localhost callback URI in Google for this to work)
```

## Verification (status: passing)

- [x] Railway build succeeds and the service stays up (Online).
- [x] Visiting the URL redirects to Google sign-in (verified: 302 → accounts.google.com).
- [x] An `@fiveelms.com` account signs in and the dashboard renders.
- [x] A non-`fiveelms.com` Google account is denied by the proxy.
- [x] A `git push` to `main` triggers an automatic redeploy.

## Troubleshooting

- **`Error 403: org_internal` at Google sign-in** — The consent screen is
  **Internal** but the project's org doesn't include the signing-in user. Fix:
  set the consent screen to **External** and **Publish** it (access stays locked
  to fiveelms.com via oauth2-proxy).
- **`redirect_uri_mismatch`** — The redirect URI in Google must exactly equal
  `OAUTH2_PROXY_REDIRECT_URL` (scheme, host, and `/oauth2/callback` path).
- **502 / app not reachable** — Confirm `PORT=8080` is set and the public domain
  targets port **8080** (Railway → Settings → Networking).
- **Service crash-loops** — oauth2-proxy needs `CLIENT_ID` / `CLIENT_SECRET` /
  `COOKIE_SECRET`. Add the variables and redeploy.
- **Redirect loop / "cookie not secure"** — `--reverse-proxy=true` (in the
  Dockerfile) must be present so oauth2-proxy trusts Railway's `X-Forwarded-Proto`.
- **Cookie secret error** — Must decode to 16, 24, or **32 bytes**.

## Notes & options

- **Access is domain-wide.** Every `@fiveelms.com` account can view this — the
  whole firm, not a subset. To limit to specific people, switch the proxy from
  `--email-domain` to an explicit allowlist (`--authenticated-emails-file`) or a
  Google Group. (Ask and this can be changed on the Railway side.)
- **The OAuth app is under a personal Google project** (`reededwards92-org`). It's
  secure (the proxy is the gatekeeper), but if you want the *company* to own the
  auth app — or want the stricter Internal lock back — recreate the OAuth client
  in a `fiveelms.com`-owned project and swap the new Client ID/secret into Railway.
- **Hardening (optional):** oauth2-proxy logs a warning that it trusts
  `X-Forwarded-*` from any IP. Low risk here (the container is only reachable via
  Railway's proxy); can be tightened with `--trusted-proxy-ip` if desired.
- **Secrets** (`CLIENT_SECRET`, `COOKIE_SECRET`) live only in Railway variables,
  never in this repo. Treat the live URL as confidential regardless.

# Gymdesk CEO Weekly Dashboard — Private Hosting

Private, always-on hosting for the Gymdesk CEO Weekly KPI dashboard
(`index.html`). The site is gated behind Google sign-in and is viewable **only
by `@fiveelms.com` Google Workspace accounts**. The data is confidential and is
never publicly accessible.

- **Live URL:** `https://<your-railway-domain>` _(fill in after Railway assigns a domain)_
- **Host:** Railway (Docker deploy from this GitHub repo)
- **Auth:** [oauth2-proxy](https://oauth2-proxy.github.io/oauth2-proxy/) → Google OAuth, restricted to `email-domain=fiveelms.com`

## How it works

```
Browser ──HTTPS──> Railway edge ──HTTP──> oauth2-proxy (this container)
                                              │
                                              ├─ not signed in?  → redirect to Google
                                              ├─ signed in, not @fiveelms.com? → 403
                                              └─ signed in & @fiveelms.com → serve /app/site/index.html
```

There is **no application code**. A single container runs `oauth2-proxy`, which
both authenticates the request and serves the static `index.html` from a
`file://` upstream. Chart.js is loaded by the browser from the public jsDelivr
CDN (the only external dependency).

## Repo contents

| File | Purpose |
|------|---------|
| `index.html` | The dashboard. **Auto-regenerated weekly — do not edit by hand.** |
| `Dockerfile` | Builds the oauth2-proxy image and copies `index.html` in. |
| `railway.json` | Tells Railway to build with the Dockerfile. |
| `publish.bat` | `git add/commit/push` helper → triggers a Railway redeploy. |
| `.dockerignore` / `.gitignore` / `.gitattributes` | Build hygiene; keep secrets out; force LF line endings. |
| `README.md` | This file. |

## Required Railway environment variables

Set these in **Railway → your service → Variables**. They are read
automatically by oauth2-proxy. **Never commit them to git.**

| Variable | Value |
|----------|-------|
| `OAUTH2_PROXY_CLIENT_ID` | Google OAuth client ID (from Google Cloud Console) |
| `OAUTH2_PROXY_CLIENT_SECRET` | Google OAuth client secret |
| `OAUTH2_PROXY_COOKIE_SECRET` | A 32-byte base64 random string (see below) |
| `OAUTH2_PROXY_REDIRECT_URL` | `https://<your-railway-domain>/oauth2/callback` |

All other settings (`provider=google`, `email-domain=fiveelms.com`, the static
upstream, `reverse-proxy`, `cookie-secure`, `skip-provider-button`, and the
`$PORT` bind) are baked into the `Dockerfile` and are **not** secret.

Generate a cookie secret (Windows PowerShell):

```powershell
$b = New-Object byte[] 32
[System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($b)
[Convert]::ToBase64String($b)
```

## Google Cloud OAuth setup (one time)

1. Go to <https://console.cloud.google.com/> and select (or create) a project.
2. **APIs & Services → OAuth consent screen**: choose **Internal** user type
   (this alone limits sign-in to the `fiveelms.com` Workspace org). Fill in app
   name, your support email, and developer contact. Save.
3. **APIs & Services → Credentials → Create Credentials → OAuth client ID**:
   - Application type: **Web application**
   - Authorized redirect URI: `https://<your-railway-domain>/oauth2/callback`
   - Create, then copy the **Client ID** and **Client Secret** into the Railway
     variables above.

> `email-domain=fiveelms.com` (in the Dockerfile) plus the **Internal** consent
> screen are two independent locks restricting access to the company.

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
to the default branch. No other steps.

## Local smoke test (optional)

```bash
docker build -t gymdesk-dash .
docker run --rm -p 4180:4180 \
  -e OAUTH2_PROXY_CLIENT_ID=... \
  -e OAUTH2_PROXY_CLIENT_SECRET=... \
  -e OAUTH2_PROXY_COOKIE_SECRET=... \
  -e OAUTH2_PROXY_REDIRECT_URL=http://localhost:4180/oauth2/callback \
  gymdesk-dash
# then open http://localhost:4180  (add the localhost callback URI in Google for this to work)
```

## Verification checklist

- [ ] Railway build succeeds and the service stays up (green).
- [ ] Visiting the URL redirects to Google sign-in.
- [ ] An `@fiveelms.com` account signs in and the dashboard renders.
- [ ] A non-`fiveelms.com` Google account is denied (403 / "not permitted").
- [ ] A `git push` of a changed `index.html` redeploys and shows the new data.

## Troubleshooting

- **`redirect_uri_mismatch`** — The redirect URI in Google must exactly equal
  `OAUTH2_PROXY_REDIRECT_URL` (scheme, host, and `/oauth2/callback` path).
- **Service crash-loops before variables are set** — Expected. oauth2-proxy
  needs `CLIENT_ID`/`CLIENT_SECRET`/`COOKIE_SECRET`. Add the variables and it
  recovers on the next deploy.
- **Redirect loop / "cookie not secure"** — Confirm `--reverse-proxy=true` is in
  the Dockerfile (it is) so oauth2-proxy trusts Railway's `X-Forwarded-Proto`.
- **Cookie secret error** — Must be 16, 24, or **32 bytes** (use the command
  above). A wrong length makes oauth2-proxy refuse to start.

## Security notes

- The OAuth **client secret** and **cookie secret** live only in Railway
  variables, never in this repo.
- Access is restricted by both `email-domain=fiveelms.com` and an Internal
  consent screen. Treat the live URL as confidential regardless.

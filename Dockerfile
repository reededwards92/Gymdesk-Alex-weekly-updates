# syntax=docker/dockerfile:1
#
# Private Gymdesk CEO Weekly dashboard.
# oauth2-proxy authenticates each request with Google (restricted to
# @fiveelms.com) and serves the static index.html from a file:// upstream.
# There is no application code to maintain.
#
# Pinned to a specific release. The -alpine variant ships /bin/sh, which we use
# to expand Railway's runtime-assigned $PORT into the listen address.
FROM quay.io/oauth2-proxy/oauth2-proxy:v7.15.2-alpine

# The dashboard. A separate weekly job regenerates ./index.html and publish.bat
# pushes it; each push triggers a Railway redeploy that re-copies this file.
COPY index.html /app/site/index.html

# Non-secret config is passed as flags below (version-controlled, readable).
# Secrets and the redirect URL come from Railway environment variables, which
# oauth2-proxy reads automatically (any OAUTH2_PROXY_* var) and merges with
# these flags:
#   OAUTH2_PROXY_CLIENT_ID       Google OAuth client ID
#   OAUTH2_PROXY_CLIENT_SECRET   Google OAuth client secret
#   OAUTH2_PROXY_COOKIE_SECRET   32-byte base64 random string
#   OAUTH2_PROXY_REDIRECT_URL    https://<railway-domain>/oauth2/callback
#
# Flag notes:
#   --http-address          bind to Railway's $PORT (4180 fallback for local)
#   --provider=google       use Google OAuth
#   --email-domain          ONLY @fiveelms.com Google accounts are let in
#   --upstream              serve /app/site/ at the site root ('#/' remaps path)
#   --reverse-proxy=true    trust Railway's X-Forwarded-* (correct https + IP)
#   --cookie-secure=true    only send the session cookie over https
#   --skip-provider-button  skip the interstitial, go straight to Google
ENTRYPOINT ["/bin/sh", "-c", "exec /bin/oauth2-proxy --http-address=0.0.0.0:${PORT:-4180} --provider=google --email-domain=fiveelms.com --upstream=file:///app/site/#/ --reverse-proxy=true --cookie-secure=true --skip-provider-button=true"]

@echo off
REM Publishes the latest dashboard to the live site (commit + push -> Railway auto-redeploys)
cd /d "%~dp0"
git add -A
git commit -m "Weekly Gymdesk dashboard update"
git push

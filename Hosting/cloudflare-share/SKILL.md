---
name: cloudflare-share
description: Share an app that runs on this Windows PC through a free Cloudflare quick tunnel (a temporary trycloudflare.com link, no account, no cloud hosting). Use whenever the user wants to share, host, demo or expose a local app with Cloudflare, mentions cloudflared or trycloudflare, wants to add a "share" option to a project, or reports that a shared link does not open (DNS_PROBE_FINISHED_NXDOMAIN, "site can't be reached", 502, 530). Not for permanent or production hosting.
---

# Share a local app through a Cloudflare quick tunnel

The app keeps running on the user's PC. `cloudflared` makes an outbound connection to Cloudflare and
forwards requests to `127.0.0.1`, so no router or firewall port is opened. The link is public: anyone
who has it can reach the app, which is why the app's own access control matters.

Start a tunnel only when the user asks for it. It publishes their PC's app to the internet.

## Before sharing

- **Access control first.** If the app has none, stop and tell the user: a quick-tunnel link alone is
  not a password. Require a long random token or a real login before any tunnel starts.
- **Reduce what a visitor can do.** Look for access to local files, admin pages, debug mode (switch it
  off), stored API keys, and uploads or expensive work without size and rate limits.
- Bind the app to `127.0.0.1`, never `0.0.0.0`.
- `cloudflared` comes only from https://github.com/cloudflare/cloudflared/releases
  (`cloudflared-windows-amd64.exe`, renamed to `cloudflared.exe`). Git-ignore it.

## Run it

`scripts/share-tunnel.ps1` starts the app with `HOST=127.0.0.1`, `PORT` and the access token in
`APP_ACCESS_TOKEN` (`-TokenVariable` renames it). It refuses to open the tunnel if the app listens beyond
this PC or if `-ProtectedPath` answers without a token.

```powershell
powershell -ExecutionPolicy Bypass -File <skill folder>\scripts\share-tunnel.ps1 -Name notes -App python `
  -AppArgs server.py -WorkingDirectory C:\work\notes -Port 8177 -HealthPath /health -ProtectedPath /api/notes
```

| Option | Effect |
|---|---|
| `-NoTunnel` | Same checks, nothing published. Run this first |
| `-NewToken` | Replace the saved token (use if it was shown to the wrong person) |
| `-Cloudflared <path>` | Use this `cloudflared.exe` instead of the one on PATH |

The app must read those variables and check the token as `Authorization: Bearer <token>`, or use its own
login. The script cannot judge what a logged-in visitor can do, so the review above is still needed.

Send the link and the token separately. The link changes on every start and works only while the PC and
the script are running. Stop with Ctrl+C. After closing the window instead, check `Get-Process cloudflared`
and stop that tunnel, or the link may stay public.

Long silent requests may be cut by the tunnel (idle streams have been seen to close after about 100
seconds), so send progress or keep-alive messages for slow operations.

## When the link does not work

Check in this order, from the PC outwards, so the failing layer is clear. `<name>` is the `-Name` value and
`<host>` the `....trycloudflare.com` name. Write `curl.exe`: in Windows PowerShell, plain `curl` is a
different command.

0. **Is this the current link?** Read it from the log:
   `Select-String "$env:TEMP\<name>-tunnel\tunnel.err.log" -Pattern 'https://[a-z0-9-]+\.trycloudflare\.com' | Select-Object -First 1`
1. **App running?** `curl.exe -i http://127.0.0.1:<port><health path>` returns 200. If not, read
   `server.err.log` in the same folder.
2. **Tunnel running?** `Get-Process cloudflared`. If not, read `tunnel.err.log`.
3. **Name resolves?** `Resolve-DnsName <host>`, then again with `-Server 1.1.1.1`.
4. **Link answers?** `curl.exe -i https://<host><health path>` returns 200.

| Symptom | Likely cause | Fix |
|---|---|---|
| `DNS_PROBE_FINISHED_NXDOMAIN` but steps 3 and 4 pass | The browser asked before the new name existed and cached "not found" | Wait a minute and reload; clear `chrome://net-internals/#dns`; `ipconfig /flushdns` |
| Resolves on 1.1.1.1 but not by default | The router or provider DNS is behind or blocking the name | Wait, or try another network (phone on mobile data) |
| HTTP 530, or an old link stopped working | That link's tunnel is gone, usually because the script was restarted | Send the current link (check 0) |
| HTTP 502 | The tunnel is up but the app behind it is not answering | Check 1, then restart the script |
| "Port is already in use" | Another program, or an earlier run, holds the port | Stop it, or choose another `-Port` |

Say which step failed and what you saw. If everything passes from this PC, say that the failure itself
was not observed and the cause is an inference.

# cloudflare-share

A skill for [Claude Code](https://claude.com/claude-code) that shares an app running on your Windows PC through a free Cloudflare quick tunnel: a temporary `trycloudflare.com` link, with no account and no cloud hosting.

It comes with a script that **refuses to publish** an app that:

- listens beyond your own PC, or
- answers a protected page without a token.

It also helps work out why a shared link does not open.

## Install

Copy this folder into one of:

- `~/.claude/skills/cloudflare-share` for every project, or
- `<your project>/.claude/skills/cloudflare-share` for one project.

Then ask Claude Code, for example "share this app with a Cloudflare link" or "my trycloudflare link does not open".

## What you need

- Windows with Windows PowerShell 5.1 or newer.
- `cloudflared.exe` from the [official releases](https://github.com/cloudflare/cloudflared/releases), on PATH or passed with `-Cloudflared`.
- An app that reads `HOST`, `PORT` and `APP_ACCESS_TOKEN` and checks the token.

## Limits

- The link is public. The two checks are not a security review: they cannot tell what a visitor with the token can do.
- Quick tunnels are for demos and testing, not for permanent or production hosting.
- Tested on one Windows 11 PC with a small made-up app. Not tested: stopping with Ctrl+C, and whether Claude picks the skill up and follows it well in other projects.

## Layout

```
SKILL.md                  the skill
scripts/share-tunnel.ps1  starts the app, checks it, opens the tunnel
LICENSE                   MIT
```

## Licence

MIT. See `LICENSE`.

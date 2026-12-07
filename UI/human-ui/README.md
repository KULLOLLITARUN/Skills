# human-ui

A skill for [Claude Code](https://claude.com/claude-code) that helps design, restyle or review a web UI so it reads as made by a person with a point of view, not as a generic AI default.

It is a process plus a checklist, not a design system:

1. **Look first.** Run the real app and take screenshots in each theme and at three widths.
2. **Plan on one page** before any code: direction, colour roles, type, density, and the one place the design may be bold.
3. **Check the plan against a list of generic patterns** (everything-one-hue palettes, cards and chips for everything, template labels, decoration with no job, generic error copy, untested states) and replace each with something specific.
4. **Build in small steps**, re-screenshot and critique with a fixed list of questions.
5. **Report honestly:** what changed, what was not seen, what is left for the owner.

It also carries rules that apply everywhere: never invent data, never carry meaning by colour alone, measured contrast, visible focus, and no new third-party service or font CDN without checking.

## What this does not claim

The rules come from community projects and design writing (see `references/SOURCES.md`). None of them came with an independent test showing that following them makes an interface read as human-made, and this skill makes no such claim either. The owner of the product is the judge. The skill tells Claude to report what it changed and what it saw, and never to declare the result "human made".

## Install

Copy this folder into one of:

- `~/.claude/skills/human-ui` for every project, or
- `<your project>/.claude/skills/human-ui` for one project.

Then ask Claude Code for UI work, for example "make this dashboard look less generic" or "review this screen".

If your project has its own design system or rules, say so. The skill tells Claude to follow the project's own system first.

## The screenshot script

`scripts/shots.mjs` drives headless Edge or Chrome through the DevTools protocol. It needs Node 22 or newer (built-in WebSocket) and Edge or Chrome installed.

```
node scripts/shots.mjs --base http://127.0.0.1:3000 --out ./shots
node scripts/shots.mjs --base http://127.0.0.1:3000 --out ./shots --actions steps.json --widths 1440,1100,760
```

Without `--actions` it opens the page and takes one screenshot per width. With `--actions` it runs a JSON list of steps: `goto`, `click`, `waitFor`, `setAttr`, `colorScheme`, `viewport`, `shot`, `eval`, `sleep`. The header of the script and `references/screenshot-recipe.md` show the format. Set `BROWSER` to the browser path if it is not at a default location.

At the end it prints any request the page made to another origin and the fonts that loaded, as a quick privacy check.

It only reads pages you point it at. Do not run it against sites you do not own.

## Layout

```
SKILL.md                         the skill
references/screenshot-recipe.md  how to capture a real, populated screen
references/SOURCES.md            what was read to write it, with licences
scripts/shots.mjs                the screenshot script
LICENSE                          MIT
```

## Credits

The text is original. The ideas draw on public writing and open projects that were read, not copied, and are listed with their licences in `references/SOURCES.md`.

## Licence

MIT. See `LICENSE`.

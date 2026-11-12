---
name: run-app
description: Launch the help-center app locally (port 3100), drive the real widget embed path (loader.js -> iframe -> bot) in headless Chrome, and screenshot pages (desktop, mobile, dark mode) to confirm UI, Tailwind, widget or loader.js changes actually work. Use when asked to run, start, preview or screenshot the app, or after any view/CSS/JS change.
argument-hint: "[paths to screenshot]"
---

# Run and check the app

| What | Where |
|---|---|
| Staff area | http://localhost:3100. `/` lists projects, then `/projects/oneview`, `/projects/oneview/articles`, `…/report`. No login. |
| Widget (iframe app) | http://localhost:3100/widget/WIDGET_KEY, with optional `?path=/v2/shop`. `bin/rails db:seed` prints the key. |

The exhibitor portal owns :5000; never stop it.

## Server (background, pid file, safe to repeat)
```sh
.claude/skills/run-app/scripts/servers.sh start    # builds Tailwind, starts :3100 unless something already answers there
.claude/skills/run-app/scripts/servers.sh status
.claude/skills/run-app/scripts/servers.sh stop     # stops only a server it started; the user's bin/dev is left alone
```
- The user's own session uses `bin/dev`, which runs the app plus `tailwindcss:watch`.
- After changing the Gemfile, `Procfile.dev` or `config/`, a running `bin/dev` must be restarted.
- Logs go to `log/app-3100.out`.
- If classes seem missing, run `bin/rails tailwindcss:build`. Tailwind only emits classes it finds in the source.

## Widget end to end (real loader on a host page)
```sh
bundle exec ruby .claude/skills/run-app/scripts/widget_smoke.rb [OUT_DIR] ["question"]
```
The script opens a page of the app as the host site, pretends to be on `/v2/shop`, and injects the embed snippet. It then prints PASS or FAIL for each of these checks:
- the launcher mounts in its shadow root
- the iframe loads under the project's CSP (http://localhost:3100 must be in allowed origins; the seeds include it)
- the Home tab shows its "Browse articles" shortcut
- the bot answers
- the panel is full screen on mobile
- the close button works

It also saves `widget_desktop.png` and `widget_mobile.png`. `SLUG=` picks a different project.

## Screenshots
```sh
bundle exec ruby .claude/skills/run-app/scripts/screenshots.rb [--mobile] [--dark] [--out DIR] / /projects/oneview /projects/oneview/report
bundle exec ruby .claude/skills/run-app/scripts/screenshots.rb --mobile --dark "/widget/$KEY?path=/v2/shop"
```
- The output defaults to `tmp/screenshots/`, which is git-ignored.
- **Look at every screenshot** with the Read tool, and check for:
  - layout breaks
  - wrapping or overflow
  - empty gaps (e.g. an empty grid cell)
  - widget contrast in dark mode
  - the brand colour applied in the widget
  - nothing cut off on a 390px-wide screen
- The staff area has no dark mode; the widget does.

## Prerequisites
- Chrome must be installed (Ferrum/Cuprite drive it).
- The databases must be migrated and seeded. If `/projects/oneview` returns 404, run `bin/rails db:seed`.

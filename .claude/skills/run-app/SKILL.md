---
name: run-app
description: Launch the help-center app locally (port 3100, widget demo at /demo), drive the real embed path in headless Chrome, and screenshot pages (desktop, mobile, dark mode) to confirm UI, CSS, widget or loader.js changes actually work. Use when asked to run, start, preview or screenshot the app, or after any view/CSS/JS change.
argument-hint: "[paths to screenshot]"
---

# Run and check the app

| What | Where |
|---|---|
| Help center | http://localhost:3100. The exhibitor portal owns :5000; never stop it. |
| Admin | http://localhost:3100/admin, as `admin@example.com` / `password` (from seeds) |
| Public site | http://localhost:3100/oneview |
| Widget demo | http://localhost:3100/demo, with `?project=slug&as=/v2/shop&user_id=42&verified=1` |

The top bar (Public site · Admin · Widget demo) and `/demo` exist only when `config.x.demo_tools` is on, which is development and test.

## Server (background, pid file, safe to repeat)
```sh
.claude/skills/run-app/scripts/servers.sh start    # builds CSS, starts :3100 unless something already answers there
.claude/skills/run-app/scripts/servers.sh status
.claude/skills/run-app/scripts/servers.sh stop     # stops only a server it started; the user's bin/dev is left alone
```
- The user's own interactive session uses `bin/dev`, which also watches the Sass.
- Logs go to `log/app-3100.out`.
- Always stop the servers when you're done.

## Widget end to end (/demo → loader.js → iframe → bot)
```sh
bundle exec ruby .claude/skills/run-app/scripts/widget_smoke.rb [OUT_DIR] ["question"]
```
It prints PASS or FAIL for each of these checks:
- the launcher mounts in its shadow root
- the iframe loads under the project's CSP
- "Suggested for this page" appears on /v2/shop
- the bot answers
- the panel is full screen on mobile
- the close button works

It also saves `widget_desktop.png` and `widget_mobile.png`. It needs seeded data, and `SLUG=` picks a different project.

## Screenshots
```sh
bundle exec ruby .claude/skills/run-app/scripts/screenshots.rb [--login] [--mobile] [--dark] [--out DIR] /oneview /oneview/search?q=cart /admin/projects/oneview
```
- The output defaults to `tmp/screenshots/`, which is git-ignored.
- **Look at every screenshot** with the Read tool, and check for:
  - layout breaks
  - wrapping or overflow
  - contrast in dark mode
  - the brand colour applied
  - nothing cut off on a 390px-wide screen

## Prerequisites
- Chrome must be installed (Ferrum/Cuprite drive it).
- The databases must be migrated and seeded. If `/oneview` returns 404, run `bin/rails db:seed`.
- If the CSS looks stale, run `bin/rails dartsass:build` (`servers.sh start` already does this).

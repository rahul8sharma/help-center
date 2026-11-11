# Help Center

A help center we own, in the style of Intercom. Staff write **articles** in Action Text and group them into **collections** inside a **project** (OneView first). Each published project gets:

- **A public help-center site** at `/<project-slug>`, with collections, articles, full-text search and "Did this answer your question?" reactions.
- **An embeddable chat widget.** A one-line `<script>` adds a launcher that opens the messenger in an iframe. The bot answers questions by searching the project's published articles with Postgres full-text search (no AI/LLM). When nothing helps, it offers a "contact the team" form, which is emailed to the project's support address.

Staff manage everything at `/admin`. Each project there has a report covering top searches, searches with no results, article feedback, contact requests and widget conversations.

## Setup

Requirements: Ruby 4.0.9 (see `.tool-versions`) and PostgreSQL. No Redis: jobs, cache and cable use Solid Queue, Solid Cache and Solid Cable.

```sh
bundle install
bin/rails db:prepare     # creates the databases and loads the schema (pg_trgm is enabled by a migration)
bin/rails db:seed        # admin user + the OneView project; prints the widget key
bin/dev                  # http://localhost:3100 (the exhibitor portal owns 5000)
```

Sign in at http://localhost:3100/session/new as `admin@example.com` / `password`. Set `SEED_ADMIN_EMAIL` and `SEED_ADMIN_PASSWORD` before seeding to choose different credentials.

| ENV | Purpose |
|---|---|
| `MAILER_FROM` | From address for outgoing mail (default `Help Center <no-reply@help-center.localhost>`) |
| `SEED_ADMIN_EMAIL`, `SEED_ADMIN_PASSWORD` | Admin created by `db:seed` |

## Embedding the widget

Each project's admin page shows its snippet. Add it to every page that should show the widget:

```html
<script src="https://HELP_CENTER_HOST/widget/v1/loader.js" data-key="WIDGET_KEY" data-color="#0f766e" async></script>
```

Browsers only show the widget on sites listed in the project's **Allowed origins**. The iframe is served with `Content-Security-Policy: frame-ancestors <allowed origins>`, or `'none'` when the list is empty.

How the loader behaves:
- It keeps an anonymous visitor id in the host page's `localStorage` (`hc_visitor_<key>`), so a visitor's conversation follows them from page to page.
- It sends the host page's path with each open. The widget's "Suggested for this page" list uses that path to match each article's page rules, e.g. `/v2/shop*`.
- It works with Turbo and Turbolinks hosts: it re-attaches after a body swap and reloads the iframe when the page has changed.
- On screens 480px wide or narrower the panel is full screen.

The widget can't use cookies, because browsers block third-party cookies in iframes. The visitor's session therefore travels as a signed `token` parameter on every widget URL, and the widget has no session cookie and no CSRF token.

### Identifying signed-in users (identity verification)

To show staff who a visitor is, call `identify` after the snippet:

```html
<script>
  window.HelpCenter = window.HelpCenter || function () { (HelpCenter.q = HelpCenter.q || []).push(arguments) };
  HelpCenter("identify", { userId: "42", name: "Ada Lovelace", email: "ada@example.com", userHash: "<%= help_center_user_hash %>" });
</script>
```

Compute `userHash` **on your server**. Never compute it in the browser:

```
userHash = HMAC-SHA256(identity_secret, user_id)   # lowercase hex
```

```ruby
OpenSSL::HMAC.hexdigest("SHA256", ENV.fetch("HELP_CENTER_IDENTITY_SECRET"), current_user.id.to_s)
```

The identity secret is on the project's admin page, visible to admins only. A conversation is marked **Verified** only when the hash matches. Without a hash, the name and email are still recorded but treated as unverified claims. **Rotate widget key and secret** issues new credentials. After rotating, update every site's snippet and every server that signs hashes.

Other commands: `HelpCenter("open")` and `HelpCenter("close")`.

### Trying it locally

`script/widget_demo` is a host page on a different origin, for testing the widget the way a real site would embed it:

```sh
bin/dev
bundle exec puma -p 3101 script/widget_demo/config.ru
open "http://localhost:3101/?key=WIDGET_KEY"     # db:seed prints the full URL
```

The seeded OneView project already allows `http://localhost:3101`. The demo page's links change the path it reports, e.g. `/v2/shop` or `/v2/bill_of_lading`, so you can watch the suggestions change.

## How search works

`Articles::SearchQuery` searches a project's published articles. It tries three passes and stops at the first one that finds anything:

1. **Every term** (`websearch_to_tsquery`), ranked with `ts_rank_cd`. The title has weight A, the summary B and the body C.
2. **Any term**, because questions contain words no article does ("how do I…").
3. **Trigram similarity on titles**, so a typo still finds something. This pass needs at least 4 letters.

The site search and the widget bot both use it, and every search is logged. Searches that found nothing appear in the project report as "articles worth writing next".

## Development

```sh
bundle exec rspec        # full suite; enforces 100% line AND branch coverage per file
bin/rubocop
bin/brakeman
```

- System specs use Cuprite, which needs Chrome. Run them with `HEADLESS=0` to watch.
- On a full run, SimpleCov fails the suite if any file in `app/` drops below 100% line or branch coverage. Single-file runs don't enforce it. The report is in `coverage/index.html`.
- Parallel runs can use separate databases and coverage directories via `TEST_ENV_NUMBER=2 COVERAGE_DIR=coverage2`. Create the extra database first with `TEST_ENV_NUMBER=2 RAILS_ENV=test bin/rails db:create db:schema:load`.

Conventions are in `CLAUDE.md`.

### Claude Code tooling

`.claude/` holds project skills (`/change-workflow`, `/rewrite-migrations`, `/coverage-check`, `/run-app`, `/add-admin-resource`, `/widget-work`, `/search-tuning`, `/update-claude-docs`, `/commit`, `/portal-integration`) and agents (`spec-writer`, `rails-reviewer`, `security-reviewer`, `ui-checker`).

There are also hooks: one runs rubocop on edited Ruby files, and another flags code changes made without a matching docs update.

Useful scripts:

```sh
.claude/skills/run-app/scripts/servers.sh start|stop|status             # :3100 app + :3101 widget demo host
bundle exec ruby .claude/skills/run-app/scripts/widget_smoke.rb          # real embed path in headless Chrome
bundle exec ruby .claude/skills/run-app/scripts/screenshots.rb --login --dark /oneview /admin
ruby .claude/skills/coverage-check/scripts/uncovered.rb app/services     # uncovered lines/branches
```

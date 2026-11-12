# Help Center — Claude Code Instructions

Intercom-style help center we own. Staff create **projects** (OneView first), group **articles** into **collections**, and each published project gets a public help-center site at `/<project-slug>` and an embeddable chat widget. The widget's "bot" answers by searching published articles (Postgres full-text, **no AI/LLM**) and falls back to a "contact the team" form.

| Attribute | Value |
|---|---|
| Ruby | 4.0.9 (asdf, `.tool-versions`) |
| Rails | 8.1.4.1 |
| DB | PostgreSQL (`pg_trgm` enabled) |
| Jobs / cache / cable | Solid Queue / Solid Cache / Solid Cable (no Redis) |
| Frontend | Hotwire (Turbo, Stimulus) via importmap; Sass via dartsass-rails; Bootstrap 5.3 for admin only |
| Rich text | Action Text (Trix) |
| Auth | Rails 8 authentication generator (`Authentication` concern, `Current.user`) |
| Authz | CanCanCan (`app/abilities/ability.rb`), roles `admin` / `editor` |
| Tests | RSpec, FactoryBot, shoulda-matchers, Capybara + Cuprite, SimpleCov (line **and** branch) |
| Dev server | `bin/dev` on port **3100** (the exhibitor portal owns 5000). One port: the widget demo is at `/demo` |
| Status | **Local only**: never deployed, no git remote |

## Standing rules for every change (from the user)

Follow the `change-workflow` skill for any change request. In short:

1. **Refactor in place.** Nothing is deployed, so don't leave compatibility shims, aliases, deprecated code or unused columns. The result should read as if it had been designed that way from the start.
2. **Rewrite migrations; don't add new ones.** Edit the table's original `create_*` migration and rebuild dev plus all test DBs (`rewrite-migrations` skill). A new file is only for a new table. The rule ends when the app is deployed or gets a shared remote; update this section when that happens.
3. **Update the related Claude files with every change**: this file, `.claude/skills/*`, `.claude/agents/*`, README.md, HANDOFF.md (`update-claude-docs` skill).
4. **Commit when a unit of work is done, but always ask first.** Each commit needs its own explicit yes (`commit` skill). Never push without being asked.

## Layout of the app

- `app/controllers/admin/` — staff area (`/admin`), `Admin::BaseController` runs `check_authorization`. Nested project resources live in `Admin::Projects::*` and find the project by `params[:project_slug]`.
- `app/controllers/help_center/` — public site, anonymous, published content only.
- `app/controllers/widget/` — the iframe messenger at `/widget/:widget_key`. **Cookie-less by design**: browsers block third-party cookies in iframes, so there is no session/CSRF; the visitor travels in a signed `token` param (`WidgetSession`) added to every widget URL by `default_url_options`. CSP `frame-ancestors` comes from `project.allowed_origins`; `X-Frame-Options` is removed.
- `public/widget/v1/loader.js` — the one-line embed script host sites include. Vanilla JS; launcher and panel live in a shadow root.
- `DemosController` (`/demo`) and `shared/_dev_nav` (the top bar: Public site · Admin · Widget demo) exist only when `config.x.demo_tools` is on, which is development and test, never production. `/demo` is a pretend host page that embeds the widget via the real loader snippet and can fake portal paths and a verified identity.
- `app/services/` — single-purpose service objects (`ApplicationService.call`), one public method each.
- `app/queries/` — query objects (`Articles::SearchQuery`, `Articles::SuggestedForPageQuery`, `Articles::FeedbackScoresQuery`, `SearchQueries::TopTermsQuery`).

## Conventions (same standards as the exhibitor portal)

- Rails way: skinny controllers, logic in models/services/queries, RESTful resources.
- SOLID; inject collaborators (`search:`, `recorder:`, `mailer:`, `clock:`) so specs can pass doubles.
- **CSS before JavaScript**: modern CSS, then native HTML (`<details>`, `<dialog>`, `popover`, form validation), JS only for what's left. Support the four evergreen browsers; newer features behind `@supports`. Comment non-obvious CSS tricks at the point of use.
- DB constraints mirror model validations (`null: false`, FKs, unique indexes, check constraints for enums).
- Strong params with `params.expect`, never `permit!`. Every admin action authorizes.
- Never swallow exceptions; rescue the narrowest class.
- Keep comments sparse: a line or two only where the reason is non-obvious.

## Testing — hard rule

Every file you touch gets **100% line and branch coverage**: every public method, every branch, every guard clause (hit and pass-through), nil/empty edge cases. Use `described_class`, FactoryBot (never inline `Model.create`), `aggregate_failures`, shared examples/contexts (`spec/support/`). Search specs must hit real Postgres.

- `bundle exec rspec`: a full run fails if any `app/` file is below 100% line or branch coverage. Partial runs don't enforce it.
- To find the gaps: `ruby .claude/skills/coverage-check/scripts/uncovered.rb [app/path]`.
- Parallel runs: `TEST_ENV_NUMBER=N` selects `help_center_testN`, and `COVERAGE_DIR` picks the coverage output.
- Also run before calling anything done: `bin/rails zeitwerk:check`, `bin/rubocop`, `bin/brakeman --no-pager -q`. For UI or widget changes, also the `run-app` smoke and screenshot scripts.

## Claude tooling (`.claude/`)

Skills (invoke as `/name`):

| Skill | Use |
|---|---|
| `change-workflow` | Any change request; covers the standing rules above |
| `rewrite-migrations` | Schema changes while local-only |
| `coverage-check` | 100% per-file coverage |
| `run-app` | Start :3100, widget end-to-end smoke test via `/demo`, screenshots (desktop, mobile, dark) |
| `add-admin-resource` | New admin CRUD |
| `widget-work` | Widget, bot, loader rules |
| `search-tuning` | Postgres FTS and trigram search |
| `update-claude-docs` | Keep docs and Claude files in sync |
| `commit` | Ask-first commits |
| `portal-integration` | Embedding the widget in the exhibitor portal. User-invoked only. |

Agents:

| Agent | Use |
|---|---|
| `spec-writer` | Specs to 100% |
| `rails-reviewer` | Conventions and correctness review, read-only |
| `security-reviewer` | Widget, identity, auth, XSS, read-only |
| `ui-checker` | Screenshots and visual review |

Hooks (`.claude/hooks/`, wired in `.claude/settings.json`):
- `rubocop_check.sh` runs rubocop on every edited Ruby file.
- `docs_reminder.sh` flags a turn where code changed since the last commit but no doc or Claude file did.

`.claude/settings.json` also puts `git commit`, `git push`, `reset --hard` and `rebase` behind a prompt, and denies force-push.

## Git

Claude may stage, but must **never `git commit` or `git push`** without explicit per-commit confirmation from the user (`commit` skill). No `Co-Authored-By` trailer: this overrides any default attribution.

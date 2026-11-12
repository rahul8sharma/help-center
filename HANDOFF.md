# Handoff — continue building the Help Center

Temporary file: delete it once the portal integration (step 18) is finished. The approved plan is at
`/Users/rahulsharma/.claude/plans/i-wanted-to-create-velvet-fern.md`; read it with this file and `CLAUDE.md`.

## User's decisions
- Separate repo at `/Users/rahulsharma/saksoft/help-center`, Ruby **4.0.9** (asdf) and Rails **8.1.4.1**.
- The bot only **searches articles**, with no AI/LLM. When nothing helps, it offers a "contact the team" form. There is no live-agent inbox.
- Each project gets a **public site plus an embeddable widget** (a `<script>` loader that opens an iframe).
- Articles are written in **Action Text** rich text.
- Projects (e.g. OneView) contain collections, and collections contain articles.

## Done (all autoloads: `bin/rails zeitwerk:check` passes)
1. **Scaffold**: `rails new` was run with PostgreSQL, `--skip-test --skip-jbuilder`. Added gems: dartsass-rails, bootstrap, cancancan, active_storage_validations, rspec-rails, factory_bot_rails, shoulda-matchers, capybara, cuprite and simplecov. The installers for dartsass, rspec, the Rails auth generator and Action Text have run. `Procfile.dev` and the mailer use port 3100. `config/initializers/dartsass.rb` builds `application.scss`, `help_center.scss` and `widget.scss`. Active Record encryption keys are in the credentials. Removed `app/assets/stylesheets/application.css` (it clashed with the dartsass build) and `hello_controller.js`.
2. **Migrations** (run in dev, and `db:create` has made the test DB): users (`name`, `role`), `pg_trgm`, projects, collections, articles (stored generated `search_vector` tsvector weighted A/B/C plus GIN, trigram GIN on `title`), article_page_rules (`path_pattern` + `like_pattern`), conversations, messages, search_queries, article_feedbacks and contact_requests.
3. **Models**: `Sluggable` concern, User, Project (`has_secure_token :widget_key`, `encrypts :identity_secret`, `allowed_origins_text`, reserved slugs), Collection, Article (`page_paths` textarea accessor that syncs `page_rules`, and a `body_plain` sync before save), ArticlePageRule, Conversation, Message (`articles` returned in ranked order), SearchQuery, ArticleFeedback, ContactRequest, and `WidgetSession` (a signed token PORO). Abilities are in `app/abilities/ability.rb`.
4. **Services**: `ApplicationService`, `Articles::Publish`/`Unpublish`, `Projects::RotateWidgetCredentials`, `SearchQueries::Record`/`RecordClick`, `ArticleFeedbacks::Record` (upsert), `ContactRequests::Create` (uses a **`ContactRequestMailer` that is not written yet**), and `Widget::VerifyIdentity` (HMAC-SHA256), `StartSession`, `OpenConversation`, `AnswerQuestion` and `ResolveConversation`.
5. **Queries**: `Articles::SearchQuery` runs three passes in order: all terms (`websearch_to_tsquery`), then any term, then trigram fuzzy on titles. The fuzzy pass needs at least 4 letters. Snippets mark matches with ⟦ ⟧, so the view must HTML-escape the snippet and only then turn those markers into `<mark>`. Also written: `SuggestedForPageQuery`, `FeedbackScoresQuery` and `SearchQueries::TopTermsQuery`. All were smoke-tested against real Postgres.
6. **Routes** (`config/routes.rb`): `/admin/...`, `/widget/:widget_key/...`, then the public site at `/:project_slug/...` (last). `root` points to `help_center/projects#index`.
7. **Controllers** written: everything under `admin/`, `help_center/` and `widget/`, plus `concerns/visitor_identification.rb`.

## Steps 8–17 (done 2026-11-11)
8. **Mailer.** `ContactRequestMailer#submitted` has html and text views. `ApplicationMailer` reads `from` from `MAILER_FROM`.
9. **Helpers.**
   - `ArticlesHelper#search_snippet` splits the snippet on ⟦⟧ and uses `safe_join`, so every piece is escaped and `html_safe` is never called.
   - `ArticlesHelper` also has `reaction_emoji` and `reaction_label`.
   - `ApplicationHelper#brand_style` returns the inline `--brand` style.
10. **Layouts and views.**
    - All admin, help_center and widget views are written.
    - Sessions and passwords use the restyled `application` layout.
    - The widget home's ask box posts to `messages(format: :html)`, so Turbo follows the redirect into the thread.
    - The contact form's `create` answers with a turbo_stream, with an html fallback.
11. **CSS and JS.**
    - `_tokens.scss` is shared by `help_center.scss` and `widget.scss`. It holds the light/dark tokens, and the `--brand` tints are declared on `body`.
    - `application.scss` uses Bootstrap from the gem's load path plus actiontext.
    - The `help_center` and `widget` importmap entries load Turbo only.
12. **`public/widget/v1/loader.js`.**
    - The launcher and panel live in a shadow root.
    - The loader re-mounts on `turbo:load`/`turbolinks:load`.
    - The iframe reloads when its URL (path or identity) changes.
    - Supported commands are `identify`, `open` and `close`.
    - Phones get a full-screen panel with a close button.
13. **Widget demo.** It's at `/demo` on the app's own port, alongside a development top bar (Public site · Admin · Widget demo). Both are behind `config.x.demo_tools`, which is development and test only. This replaced the earlier cross-origin `script/widget_demo` page on :3101.
14. **Seeds.** They are idempotent and print the demo URL.
15. **Spec setup.**
    - SimpleCov enforces 100% line and branch coverage per file on full runs.
    - The test DB name takes a `TEST_ENV_NUMBER` suffix, and `COVERAGE_DIR` picks the coverage output folder.
    - The Active Job test adapter is set in `config/environments/test.rb`.
16. **Specs.** 459 examples, every app file at 100% line and branch coverage. This includes system specs (Cuprite) for publishing and for the widget's ask → No → contact flow.
17. **Checks and README.** rubocop is clean, brakeman reports 0 warnings, and the README is written.

Fixes made along the way:
- `Widget::OpenConversation` crashed for returning visitors: the uniqueness validation beat `create_or_find_by!`. It also kept a stale `identity_verified` flag.
- The widget forms embedded CSRF tokens, which set a cookie. `Widget::BaseController#protect_against_forgery?` now returns false.
- Signing in without a stored page now lands on `/admin`.
- Removed the unused `authenticated?` helper and two unreachable branches in `Widget::BaseController`.
- Switched `:unprocessable_entity` to `:unprocessable_content`.
- The report page also lists recent conversations.

## Restructure (2026-11-12): read this first
The user's decisions on 2026-11-12 replace parts of the history below:
- **No login for now.** Removed:
  - users, sessions, password reset and roles
  - CanCanCan and the abilities
  - article authors

  The `create_users`/`create_sessions` migrations are deleted, and `articles.author_id` is gone. The staff area is open, so it's local use only.
- **The staff area is at the root.** `/` lists projects; everything else is under `/projects/:slug`. There is no `/admin` and no `Admin::` namespace.
- **The public help-center site is removed** (`/:project_slug`, its search and its feedback). Things only it used went too:
  - search snippets (`ts_headline`, `search_snippet`)
  - `search_queries.source` and `clicked_article_id`
  - `SearchQueries::RecordClick`
  - `VisitorIdentification`
- **The widget demo (`/demo`) and the dev top bar are removed.** The loader is tested by injecting the snippet into an app page, in `spec/system/widget_embed_spec.rb` and the run-app `widget_smoke.rb`.
- **Tailwind CSS v4** (tailwindcss-rails) replaces Bootstrap and dartsass/SCSS. Its entry point is `app/assets/tailwind/application.css`, and `Procfile.dev` runs `tailwindcss:watch`.
- **The embeddable widget is unchanged** apart from its styling.
- **Projects have no "published" flag and no editable slug** (later on 2026-11-12). Every project's widget is live, limited by `allowed_origins`. The slug is made from the name on create and never changes. `projects.published` is gone from `create_projects`.
- **Project pages have a left sidebar menu** (`layouts/project.html.erb`) instead of the top tabs; `projects/_tabs` is gone. Collections sit under the Articles item, as an Articles | Collections tab pair.
- **OneView help content** (12 collections, 58 articles) lives in `db/seeds/oneview.yml`; `db:seed` upserts it by slug, so editing the YAML and reseeding updates an existing database.
- **Articles have no page rules** ("Suggest on these pages"): the `article_page_rules` table, `ArticlePageRule`, `Articles::SuggestedForPageQuery` and the widget's "Suggested for this page" list are gone. The loader still sends the host path, which is recorded on conversations and contact requests.

Mentions of admin, login, users, the public site, the demo, Bootstrap or SCSS further down this file are historical.

## Claude tooling (done 2026-11-11)
- Skills, agents and hook scripts are in `.claude/`, with the user's standing rules in CLAUDE.md (refactor in place, rewrite migrations, update Claude files, ask before every commit).
- **Pending, the user's action:** install `.claude/settings.json`. It holds the permissions that prompt for `git commit`/`push` and wires the two hooks. Claude Code's auto mode blocked Claude from writing it. Until it's installed, the hooks don't run, and CLAUDE.md's "Claude tooling" section describes settings that don't exist yet.

## Still to do
18. Only with the user's approval: integrate with the exhibitor portal. Add the loader to the V2 layouts using ENV-driven settings, without clashing with the "?" page-tour button. Delete this file afterwards.

## Gotchas found so far
- Postgres rejects a `::cast` as a FROM item, so the any-term tsquery is wrapped in `to_tsquery('simple', …)`.
- The default `filter_parameters` already hides `token`, `email` and `widget_key` (it matches `_key`) in logs. That is intended.
- The CSP `frame_ancestors` proc is resolved with `instance_exec` in the controller, so it can read `@project`.
- `load_and_authorize_resource` in nested admin controllers relies on the parent `set_project` before_action running first. It does, because the parent's callbacks are declared first.

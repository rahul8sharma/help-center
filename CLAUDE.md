# Help Center — Claude Code Instructions

Intercom-style help center we own. Staff create **projects** (OneView first) and group **articles** into **collections** in the staff area at the root URL. Every project gets an embeddable chat widget; it loads only on the sites in its allowed origins. A project's URL slug is made from its name when it is created and never changes. The widget's "bot" answers by searching published articles (Postgres full-text, **no AI/LLM**) and falls back to a "contact the team" form. There is no public help-center site.

| Attribute | Value |
|---|---|
| Ruby | 4.0.9 (asdf, `.tool-versions`) |
| Rails | 8.1.4.1 |
| DB | PostgreSQL (`pg_trgm` enabled) |
| Jobs / cache / cable | Solid Queue / Solid Cache / Solid Cable (no Redis) |
| Frontend | Hotwire (Turbo, Stimulus) via importmap; **Tailwind CSS v4** via tailwindcss-rails (standalone CLI, no Node), with the forms and typography plugins |
| Rich text | Action Text (Trix) |
| Auth | **None for now**: no login, users or roles. The staff area is open to anyone who can reach the server, so never expose it beyond the local machine until login exists. Popups and emails make this a hard requirement: anyone in the staff area can put a branded modal over every page of every embedding site, and email every contact. |
| Tests | RSpec, FactoryBot, shoulda-matchers, Capybara + Cuprite, SimpleCov (line **and** branch) |
| Dev server | `bin/dev` on port **3100** (the exhibitor portal owns 5000); runs the app and `tailwindcss:watch` |
| Status | **Local only**: never deployed, no git remote |

## Standing rules for every change (from the user)

Follow the `change-workflow` skill for any change request. In short:

1. **Refactor freely, in place.** This is a new, local-only project (never deployed, no remote, no users), so feel free to refactor or change anything that makes it better, without asking first. Don't leave compatibility shims, aliases, deprecated code or unused columns. The result should read as if it had been designed that way from the start.
2. **Rewrite migrations; don't add new ones.** Edit the table's original `create_*` migration and rebuild dev plus all test DBs (`rewrite-migrations` skill). A new file is only for a new table. The rule ends when the app is deployed or gets a shared remote; update this section when that happens.
3. **Update the related Claude files with every change**: this file, `.claude/skills/*`, `.claude/agents/*`, README.md (`update-claude-docs` skill).
4. **Commit when a unit of work is done, but always ask first.** Each commit needs its own explicit yes (`commit` skill). Never push without being asked.
5. **Use Intercom as the reference for every feature**: its behaviour, UI polish and the related options it offers, within this app's limits (no AI/LLM, no login). Suggest what the request leaves out but Intercom has, and say what was added.
6. **Every new feature updates the Activity log.** Whatever staff or the REST API can create, change or delete is audited (`include Audited`, `AuditEvent::TYPES`, the type check constraint, `Current.actor` on the write path), and the Activity page must still describe it clearly. See the `change-workflow` skill, rule 6.

## Layout of the app

- `ProjectsController` and `app/controllers/projects/`: the staff area. It lives at the root: `/` lists projects, and everything else is under `/projects/:slug`. Nested resources (`Projects::ArticlesController`, `CollectionsController`, `ReportsController`, `ConversationsController`, `CredentialsController`, `SettingsController`, `IntegrationsController`, `AuditLogsController`, `CopiesController`, `EnablementsController`, `RolesController`, `PopupsController`, `NpsSurveysController`, `EmailCampaignsController`, `EmailPreviewsController`, `ContactsController`, `Articles::PublicationsController`, `Popups::ActivationsController`, `NpsSurveys::ResponsesController`, `NpsSurveys::ActivationsController`, `EmailCampaigns::{Recipients,Deliveries,Schedules,TestEmails}Controller`, `Contacts::SubscriptionsController`) inherit `Projects::BaseController`, which finds the project by `params[:project_slug]`. Records are always looked up through `@project`, so another project's record is a 404. Projects can't be deleted (no destroy route). `projects.enabled` is switched by `Projects::EnablementsController` (POST enables, DELETE disables). Project pages (those controllers plus `ProjectsController#show`) use the `project` layout: a left sidebar menu (Overview, Articles, Popups, NPS surveys, Emails, Contacts, Roles, Report, Activity, Integration, Settings) nested inside `application` via `content_for :content`. Collections live under the Articles item: articles and collections pages show `projects/_articles_tabs` (Articles | Collections) above the page.
- Keys: a project has a **Project ID** (`public_id`, the slug), a public **widget key** (the `<script>` tag), a secret **identity secret** (signs `userHash`) and a secret **API key** (`hc_sk_…`, deterministic-encrypted so `Project.find_by_api_key` can look it up; `api_key_last_used_at` via `record_api_use!`). Settings (`Projects::SettingsController`) shows them, with Copy (Stimulus `clipboard`) and a per-key Regenerate (`Projects::CredentialsController`, `PATCH /projects/:slug/credentials/:id`, `Project#regenerate_credential!`). Settings also holds `require_verified_identity` (`Widget::StartSession` then drops unverified name, email and user ID).
- Integration (`Projects::IntegrationsController`): the install guide. Its code comes from `IntegrationGuide` (`app/models/integration_guide.rb`), filled with the project's URL, widget key and colour; secrets appear only as environment variable names. Language tabs are CSS-only (`.code-tabs` in application.css, up to 8). The user-hash snippets must keep matching `Widget::VerifyIdentity` (Ruby, Node.js and Python were checked by running them; PHP, Java, C# and Go were not, as their runtimes aren't installed).
- Audit log ("Activity", `Projects::AuditLogsController`, HTML and CSV): the `Audited` concern (in Project, Article, Collection, Role, Popup, NpsSurvey, EmailCampaign, Contact) writes an `AuditEvent` on each create, update and delete, with each changed field before and after (secrets only as "[hidden]"; Action Text bodies as plain text; roles via `RoleAudience#extra_audit_changes`). It's credited to `Current.actor`: `Actor.staff` in the staff area (`AuditActor` concern) and `Actor.api` in the REST API. With no actor (seeds, the console, the widget, jobs, email links) nothing is logged. `AuditEvent#summary` names an email's status change ("Sent email", "Scheduled email", "Unscheduled email") and a contact's (un)subscribe. **No login yet**, so `Actor.staff` is a fixed placeholder, "Rahul Sharma <rahul.sharma@saksoft.com>", as the user asked; when login arrives, build the actor from the signed-in user and add a user reference to `audit_events`. A new staff-managed model should `include Audited` and be added to `AuditEvent::TYPES` and the table's type check constraint.
- `app/controllers/api/v1/`: the **REST API** for servers. `Api::V1::BaseController < ActionController::API`: `Authorization: Bearer <API key>`, JSON only (`{ data:, meta: }` or `{ error: { status, message, details } }`), 300 requests a minute, works while the project is disabled. Endpoints: project, collections, articles (index/show/search), contact_requests (create), popups (CRUD), nps_surveys (index/show, responses) and contacts (CRUD; POST upserts by `user_id`). JSON shapes live in `app/serializers/` (`*Serializer.call`, `RichTextHtml`). See the `rest-api` skill.
- `app/controllers/widget/` — the iframe messenger at `/widget/:widget_key`. **Cookie-less by design**: browsers block third-party cookies in iframes, so there is no session/CSRF; the visitor travels in a signed `token` param (`WidgetSession`) added to every widget URL by `default_url_options`. CSP `frame-ancestors` comes from `project.allowed_origins`; `X-Frame-Options` is removed.
- A disabled project's widget renders `widget/unavailable` (404, no tab bar, still frameable by its allowed origins). `Widget::BaseController` declares its CSP before `set_project`, because rendering there halts the chain.
- Roles: `Role` (per project: name and key), with the joins `ArticleRole` and `PopupRole`. The `RoleAudience` concern (Article, Popup) gives `audience`, `everyone` or `restricted` (then at least one of the project's roles), and `visible_to(role_keys)`. `Article.visible_to` is what the widget shows, via `Widget::BaseController#visible_articles`, and `Articles::SearchQuery`/`Widget::AnswerQuestion` take `roles:`. A visitor's role keys come from `identify` and are kept in `WidgetSession` only when `userHash` (HMAC of `"<user id>|<sorted roles>"`) verifies (`Widget::VerifyIdentity`). The Roles tab is `Projects::RolesController`.
- Popups: `Popup` (title, Action Text `body`, footer text, optional link, `RoleAudience`, `frequency` once/limited/always with `max_views`, optional `starts_at`/`ends_at`, `active`) are announcements the loader shows over the host site's pages, in an iframe at `/widget/:key/popup` (`Widget::PopupsController`, `Widget::ShowPopup`, `app/javascript/widget_popup.js`, which talks to the loader by `postMessage`). `PopupView` counts views per `WidgetSession#viewer_key`. Staff manage them in the Popups tab (`Projects::PopupsController`, `Projects::Popups::ActivationsController`); the show page is a preview. See the `widget-work` skill.
- NPS surveys: `NpsSurvey` (question, 0–10 end labels, a follow-up per group — detractors 0–6, passives 7–8, promoters 9–10 — and a thank-you message; `RoleAudience`, `DisplayRules`, `Audited`). The loader's popup iframe shows a due popup first, else a due survey (`Widget::ShowSurvey`: live, for the visitor's roles, due, and not yet answered by them), as a corner card (`data-placement="corner"`, no backdrop, no focus taken). Answers go to `Widget::NpsResponsesController` (score first, saved at once, then the follow-up comment, then thanks that close themselves). `NpsResponse` is one per viewer per survey. `NpsSurveys::ResultsQuery` gives the NPS (% promoters − % detractors), the group split, the score distribution, the response rate and a 12-week trend. The results page has Overview (charts, inline SVG and CSS bars; the group colours `nps-detractor`/`nps-passive`/`nps-promoter` are a validated diverging scale) and Responses (filters, CSV) tabs.
- Contacts: `Contact` (per project: `external_id` = the site's user id, unique; `name`, `email`, `role_keys` as sent, not tied to the roles table; `first_seen_at`/`last_seen_at`; `unsubscribed_at`), like Intercom's users. Recorded by `Contacts::Track` (an upsert) from `Widget::BaseController#set_widget_session` whenever a **verified** session starts (each host page opens the widget/popup frame without a token), and by the REST API. The userHash signs the user id and roles, not the email, so the widget only fills in a **missing** email (a replayed hash mustn't redirect someone's mail; the REST API changes it), the name updates freely, and an identify without roles keeps the roles the API set. The Contacts tab (`Projects::ContactsController`, `Contacts::SubscriptionsController`) lists, filters, shows (with the emails they got), unsubscribes/resubscribes and deletes them.
- Emails: `EmailCampaign` (name, subject, preheader, from_name, reply_to, template `branded`/`plain`, Action Text `body`, `RoleAudience`, status draft → scheduled → sending → sent, `scheduled_at`, `sent_at`), like Intercom outbound emails. `EmailVariables` fills `{{first_name | fallback: "there"}}`-style variables (HTML-escaping contact values in the body); unknown ones fail validation. `recipients` = audience contacts that are `emailable` (an email, not unsubscribed). `send_now!`/`schedule!` → `DeliverEmailCampaignJob` (row-locked `start_sending!`, then `deliver!` inserts one `EmailDelivery` per recipient and queues `SendEmailDeliveryJob` each; production also sweeps `EmailCampaign.due` every minute in `config/recurring.yml`). `EmailCampaignMailer#campaign` adds the open pixel, signed click links and `List-Unsubscribe` (one-click) headers; `#preview` is the untracked copy for the staff live preview (`EmailPreview`, `Projects::EmailPreviewsController` returns a Turbo Stream into a sandboxed `srcdoc` iframe; Stimulus `email-preview` and `variable-picker`) and test sends. Public links live under `/email/{open.gif,click,unsubscribe}?token=` (`EmailDeliveries::OpensController`, `ClicksController`, `UnsubscribesController`, not `ApplicationController`, no CSRF or session: the token is the credential, and it's in the query string so `filter_parameters` keeps it out of logs). Click links are signed per delivery (`EmailDelivery#link_purpose`, by id, as the purpose is readable in logs). The mailer drops any href that isn't web or mailto after variables are filled in. Stats: `EmailCampaigns::StatsQuery`. A sent email can't be edited. In development mail goes to the dev mailbox at `/letter_opener` (`letter_opener_web`).
- `DisplayRules` (Popup, NpsSurvey): `active`, the optional `starts_at`/`ends_at` schedule and `frequency` (once, `limited` to `max_views` 2–50, always), with `live`, `due_for(viewer)`, `state`, `frequency_text` and `view_counts`. Each model `has_many :views` of a `ViewTally` model (PopupView, NpsSurveyView: one row per `WidgetSession#viewer_key`, counted by an atomic upsert). Staff forms share `projects/_display_rules_fields`, `_display_state` and `_schedule`.
- Widget tabs: `Project#widget_tabs` switches Home, Ask AI, Articles and Support on or off per project. Widget controllers gate theirs with `requires_tab`, and views hide links to tabs that are off (see the `widget-work` skill).
- `public/widget/v1/loader.js` — the one-line embed script host sites include. Vanilla JS; launcher and panel live in a shadow root.
- `app/assets/tailwind/application.css`: the single Tailwind entry, built to `app/assets/builds/tailwind.css` and used by both layouts (`application` for staff, `widget` for the iframe). It defines:
  - the `brand` and `brand-ink` colours, which read the inline `--brand` that `brand_style` puts on `<body>`
  - a few `@layer components` classes (`btn*`, `card`, `input`, `label`, `hint`, `badge` (rounded-full status pill), `chip` (rounded-md tag, e.g. widget tabs and websites), `btn-brand`, `widget-input`, `widget-card`, `widget-row`, `widget-tile`)
  - widget icons are inline SVGs from `WidgetHelper#widget_icon`
  - `text_color_on(hex)` (ApplicationHelper) picks dark or white text for a brand-coloured surface, such as the project initial tiles
  - the Trix styles (actiontext.css is imported)

  Everything else is utilities in the views. The loader's inline shadow-root CSS is the one exception: it runs on host sites.
- `app/services/` — single-purpose service objects (`ApplicationService.call`), one public method each. The project list's Copy button opens `projects/copies/new` in a modal `<dialog>` (Turbo frame `modal`, plus the Stimulus `dialog` controller for `showModal()`). `Projects::BuildCopy` prefills the form as "<name> (copy)", and `Projects::Duplicate` saves it with the collections, roles, articles, popups, NPS surveys and emails (as drafts). The copy gets a new widget key and identity secret and none of the visitor data (contacts included). `ProjectParams` holds the form fields that edit and copy share.
- `app/queries/` — query objects (`Articles::SearchQuery`, `Articles::FeedbackScoresQuery`, `SearchQueries::TopTermsQuery`, `NpsSurveys::ResultsQuery`, `EmailCampaigns::StatsQuery`).
- Staff lists (articles, collections, roles, popups, NPS surveys and their responses, emails, recipients, contacts) paginate 10 per page with `Pagination` (`app/models/pagination.rb`, no gem) and the `shared/_pagination` partial, which takes a `path:` lambda so each list keeps its filters in the page links.

## Conventions (same standards as the exhibitor portal)

- Rails way: skinny controllers, logic in models/services/queries, RESTful resources.
- SOLID; inject collaborators (`search:`, `recorder:`, `mailer:`, `clock:`) so specs can pass doubles.
- **CSS before JavaScript**: modern CSS, then native HTML (`<details>`, `<dialog>`, `popover`, form validation), JS only for what's left. Support the four evergreen browsers; newer features behind `@supports`. Comment non-obvious CSS tricks at the point of use.
- DB constraints mirror model validations (`null: false`, FKs, unique indexes, check constraints for enums).
- Strong params with `params.expect`, never `permit!`.
- Styling is Tailwind utilities in the views. Add a component class to `application.css` only for a pattern repeated across many pages. Widget styles honour the project brand (`bg-brand`, `text-brand-ink`, `bg-brand/10`) and dark mode (`dark:`).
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
| `run-app` | Start :3100, widget end-to-end smoke test (real loader), screenshots (desktop, mobile, dark) |
| `add-resource` | New staff CRUD under a project |
| `widget-work` | Widget, bot, loader rules |
| `search-tuning` | Postgres FTS and trigram search |
| `update-claude-docs` | Keep docs and Claude files in sync |
| `commit` | Ask-first commits |
| `rest-api` | REST API endpoints, auth, JSON shapes and the Integration page's code samples |
| `portal-integration` | How the exhibitor portal embeds the widget, and what to check when changing either side. User-invoked only. |

Agents:

| Agent | Use |
|---|---|
| `spec-writer` | Specs to 100% |
| `rails-reviewer` | Conventions and correctness review, read-only |
| `security-reviewer` | Widget, identity, XSS, the open staff area, read-only |
| `ui-checker` | Screenshots and visual review |

Hooks (`.claude/hooks/`, wired in `.claude/settings.json`):
- `rubocop_check.sh` runs rubocop on every edited Ruby file.
- `docs_reminder.sh` flags a turn where code changed since the last commit but no doc or Claude file did.

`.claude/settings.json` also puts `git commit`, `git push`, `reset --hard` and `rebase` behind a prompt, and denies force-push.

**Not installed yet (the user's action):** Claude Code's auto mode blocked Claude from writing `.claude/settings.json`, so until the user adds it the hooks don't run and git commands aren't behind a prompt. Its intended contents were drafted in an earlier session.

## Exhibitor portal integration

The OneView portal (`/Users/rahulsharma/saksoft/exhibitor-portal`, :5000) embeds the widget on every V2 page and the profile page: `layouts/_help_center.html.erb` there, rendered by `layouts/v2` and `layouts/profile`, with `HelpCenterHelper` signing the user id. For now (the user's choice) the help center URL, the OneView widget key and the identity secret are **hardcoded** as constants in that helper, not read from ENV, so reseeding this app or rotating the key breaks the portal until the constants are updated. Changing the identify payload, the loader URL or the HMAC here breaks the portal; see the `portal-integration` skill.

## Gotchas

- Postgres rejects a `::cast` as a FROM item, so the any-term tsquery is wrapped in `to_tsquery('simple', …)`.
- The default `filter_parameters` already hides `token`, `email` and `widget_key` (it matches `_key`) in logs. That is intended.
- Inside `module Projects`, `EmailCampaigns::…` and `Contacts::…` resolve to the nested controller modules, so reach the top-level ones as `::EmailCampaigns::StatsQuery` (as with `::NpsSurveys`).
- Production's `action_mailer.default_url_options` host is still `example.com`: set the real host before deploying, or every email's unsubscribe, tracking and click links break.
- Brakeman's one ignored warning (`config/brakeman.ignore`) is the email click redirect: its target is a signed value only the mailer creates.
- The CSP `frame_ancestors` proc is resolved with `instance_exec` in the controller, so it can read `@project`.

## Git

Claude may stage, but must **never `git commit` or `git push`** without explicit per-commit confirmation from the user (`commit` skill). No `Co-Authored-By` trailer: this overrides any default attribution.

# Help Center

A help center we own, in the style of Intercom. Staff write **articles** in Action Text and group them into **collections** inside a **project** (OneView first).

Every project gets an **embeddable chat widget.** A one-line `<script>` adds a launcher that opens the messenger in an iframe. It has up to four tabs, which staff switch on and off per project: **Home** (greeting and shortcuts), **Ask AI** (the bot), **Articles** (collections to browse) and **Support** (the contact form). The bot answers by searching the project's published articles with Postgres full-text search (no AI/LLM). When nothing helps, it offers a "contact the team" form, which is emailed to the project's support address.

Staff work in the app itself, starting at the root URL: `/` lists the projects in a table (name, allowed websites, widget tabs, article count, status), each with Open, Edit, Copy and Enable/Disable. Projects are never deleted. Disabling one keeps it editable, but its widget only tells visitors that help isn't available. Copy opens the project form in a modal, prefilled as "<name> (copy)", so the name, tabs or anything else can be changed first. The copy gets the same collections and articles but its own widget key and identity secret, and none of the original's conversations or reports. Each project has its articles (each Draft, Published or Archived, and shown to everyone or to chosen roles), collections, roles, popups, NPS surveys, emails, contacts, the embed snippet, and a report covering top questions, questions with no answer, article feedback, contact requests and widget conversations.

> **No login for now.** Anyone who can reach the server can edit content and see each project's identity secret, can put a popup over every page of the sites that embed the widget, and can email every contact. Keep it on your machine (`bin/dev` listens on localhost only) until login is added; it must not be deployed without one.

## Setup

Requirements: Ruby 4.0.9 (see `.tool-versions`) and PostgreSQL. No Redis: jobs, cache and cable use Solid Queue, Solid Cache and Solid Cable.

```sh
bundle install
bin/rails db:prepare     # creates the databases and loads the schema (pg_trgm is enabled by a migration)
bin/rails db:seed        # the OneView project with 12 collections, 58 articles (db/seeds/oneview.yml) a "new OneView" release popup, the "OneView NPS" survey and a draft "New OneView launch" email; prints the widget key
bin/dev                  # http://localhost:3100: the app plus the Tailwind watcher (the exhibitor portal owns 5000)
```

Styling is Tailwind CSS v4, via `tailwindcss-rails` (standalone CLI, no Node). The single entry point is `app/assets/tailwind/application.css`.

| ENV | Purpose |
|---|---|
| `MAILER_FROM` | From address for outgoing mail (default `Help Center <no-reply@help-center.localhost>`). Emails to contacts use its address with the email's own From name. |

In development nothing reaches a real inbox: every email the app sends (contact requests, test emails, sent emails) lands in the dev mailbox at http://localhost:3100/letter_opener (`letter_opener_web`).

## Embedding the widget

A project's **Integration** page has this snippet filled in (plus React, Next.js, Vue, Angular and Rails versions). Add it to every page that should show the widget:

```html
<script src="https://HELP_CENTER_HOST/widget/v1/loader.js" data-key="WIDGET_KEY" data-color="#0f766e" async></script>
```

Browsers only show the widget on sites listed in the project's **Allowed origins**. The iframe is served with `Content-Security-Policy: frame-ancestors <allowed origins>`, or `'none'` when the list is empty.

How the loader behaves:
- It keeps an anonymous visitor id in the host page's `localStorage` (`hc_visitor_<key>`), so a visitor's conversation follows them from page to page.
- It sends the host page's path with each open. The widget records it on conversations and contact requests, so staff can see where the visitor was.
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

#### Roles: articles for some visitors only

Staff create **roles** in a project's Roles tab (a name and a key), and each article is shown to **Everyone** or to **specific roles**. To give a visitor roles, send their role keys and sign them together with the user id:

```js
HelpCenter("identify", { userId: "42", name: "Ada", email: "ada@example.com", roles: ["exhibitor"], userHash: "..." });
```

```
userHash = HMAC-SHA256(identity_secret, user_id + "|" + roles)   # roles: keys trimmed, lowercased, de-duplicated, sorted, joined with ","
```

Without roles, the hash stays `HMAC-SHA256(identity_secret, user_id)`. User ids may not contain `|`, and role keys are lowercase letters, numbers, `-` and `_`; anything else never verifies or is dropped. Roles count only when the hash verifies, so an anonymous or unverified visitor sees only the articles for everyone, in the bot's answers, the Articles tab and article pages alike. The seeded OneView project has the exhibitor portal's twelve user roles (keys as in its `User::ROLES`), and every seeded article is shown to Admin and Super Admin plus a random one to four of the others (the same ones on every run of `db:seed`).

The identity secret is on the project's **Settings** page; the Integration page has the signing code in Ruby, Node.js, Python, PHP, Java, C# and Go. With **Require verified identity** on (Settings), a visitor whose hash doesn't verify is treated as anonymous: their name, email and user ID are dropped. A conversation is marked **Verified** only when the hash matches. Without a hash, the name and email are still recorded but treated as unverified claims. **Rotate widget key and secret** issues new credentials. After rotating, update every site's snippet and every server that signs hashes.

Other commands: `HelpCenter("open")` and `HelpCenter("close")`.

### Popups

Staff write **popups** in a project's Popups tab: announcements that appear over the pages of every site that embeds the widget, with no change on those sites. Each popup has:
- a title (up to 80 characters) and a rich-text description (up to 1,000 characters of text)
- optional footer text (up to 160 characters) and a link, shown as a button that opens in a new tab ("Learn more" unless you name it)
- who sees it: everyone, or specific roles (as with articles, roles count only when the `userHash` verifies)
- how often: once per person, a set number of times (2 to 50), or on every page view. A verified user is one person across devices; anyone else is counted per browser.
- an optional start and end time (UTC), and an Active switch that can be flipped at any time from the list or the popup's page

On each page view the loader asks the help center, in a hidden iframe, whether a popup is due. If one is, it shows it centred over a dimmed page; the X, Escape or a click on the backdrop closes it. One popup shows at a time, the newest first. Call `identify` before the loader script, so popups for some roles are shown to the right people. The popup's page in the staff area previews it and shows how many people have seen it.

### NPS surveys

Staff create **NPS surveys** in a project's NPS surveys tab: "How likely are you to recommend us?" on a 0–10 scale, then a follow-up question that depends on the answer (one each for detractors 0–6, passives 7–8 and promoters 9–10; leave one empty to thank that group straight away), then a thank-you message. Who sees a survey, how often and when work as for popups, and someone who has answered is never asked again. The form has a live preview of each step.

On the host site a survey appears as a card in the corner, above the launcher, without dimming the page. A page shows at most one thing: a due popup first, otherwise a due survey. The score is saved as soon as it's picked, so a visitor who closes the card still counts.

The list shows each survey's roles, how often it's shown, how many people answered and its NPS (% promoters − % detractors, from −100 to 100). Its results page has an **Overview** tab (NPS, response rate, the group split, every score's count and the NPS week by week) and a **Responses** tab (each answer and comment, filterable by group and to those with comments, and downloadable as CSV). The seeded OneView project has an active "OneView NPS" survey, asked once of everyone.

### Contacts and emails

Like Intercom, the help center keeps a **contact** for each signed-in user your site tells it about, and staff can **email** them.

**How people become contacts.** Intercom stores a user whenever its messenger boots with a `user_id` (and email, name and custom attributes), or when your server creates them through its API. This works the same way:
1. **Automatically, from the widget.** When a page calls `HelpCenter("identify", { userId, name, email, roles, userHash })` and the `userHash` verifies, the user is added to the project's Contacts, or brought up to date, each time they open a page (`Contacts::Track`). Their name, email and roles are kept, with when they were first and last seen. Visitors who aren't signed in, or whose hash doesn't verify, are never added. The exhibitor portal already sends all of this, so its users appear as they use it.
2. **From your server**, with `POST /api/v1/contacts` (create or update by `user_id`), to add people before they visit, or to keep names, emails, roles and unsubscribes in step.

The `userHash` signs the user ID and roles but not the email, so the widget only fills in an email the contact doesn't have yet: a copied hash can't redirect someone's emails. Change an email through the API. Names update from the widget; a page that sends no roles keeps the roles the API set. The Contacts tab lists everyone, searchable and filterable by role and by whether they can be emailed. Each contact's page shows the emails they got, with buttons to unsubscribe, resubscribe or delete them.

**Emails** (the Emails tab) are written like an Intercom outbound email:
- an internal name, the subject, the preview text inboxes show after it, the From name (default: the project's name) and a Reply-to (default: the project's support email)
- the message in Action Text, in a **Branded** template (brand-colour header above a white card) or a **Plain** one (like an email from a person)
- **variables**, filled in per person, in the subject, preview text and message: `{{first_name}}`, `{{last_name}}`, `{{name}}`, `{{email}}`, `{{user_id}}`, `{{project_name}}`, each with an optional fallback: `{{first_name | fallback: "there"}}`. Insert buttons add them at the cursor; a misspelt one is flagged in the preview and stops the email being saved.
- **send to** everyone or only contacts with chosen roles. Contacts without an email address, and those who unsubscribed, are skipped.

The form has a **live preview**: the real email, rendered by the mailer, with an inbox header, as a sample person or any contact, at desktop or phone width, with how many contacts it will go to. A saved email can be sent as a **test** (with "[Test]" in the subject) to any address, **sent now**, or **scheduled** for a time (UTC). Once sent it can't be changed. Its page then shows how many were sent and failed, the open, click and unsubscribe rates, and a **Recipients** tab with each person's status, filterable and searchable.

Every email carries an **unsubscribe** link and one-click unsubscribe headers (`List-Unsubscribe`, as Gmail and Yahoo require of bulk senders). Opens are counted with a tracking image and clicks through signed redirect links, so opens are approximate, as with every email tool. Sending runs in background jobs (`DeliverEmailCampaignJob`, then `SendEmailDeliveryJob` per person); mail server hiccups are retried. The seeded OneView project has a draft "New OneView launch" email for everyone.

### Trying it locally

The seeded OneView project allows `http://localhost:3100` and `http://localhost:5000` (the portal) to embed the widget. To try it:
- **The widget on its own:** open `http://localhost:3100/widget/WIDGET_KEY?path=/v2/shop`. `db:seed` prints the key.
- **The full embed path** (a host page, then `loader.js`, then the iframe): run `bundle exec ruby .claude/skills/run-app/scripts/widget_smoke.rb`. It also runs as `spec/system/widget_embed_spec.rb`.
- **In the exhibitor portal:** the portal renders the snippet on every V2 page and the profile page. For now the help center URL, widget key and identity secret are hardcoded in its `HelpCenterHelper`. Update them there if you reseed this app or rotate the key. Conversations from signed-in portal users show as **Verified**.

## Activity (audit log)

Each project's **Activity** page lists every change to its articles, collections, roles, popups, NPS surveys, emails (including sending and scheduling), contacts and settings, newest first: who made it, when, whether in the staff area or through the REST API, and each changed field before and after. Keys are never shown, only that they were regenerated. It can be filtered by type, action and source, and downloaded as CSV.

There is no login yet, so every staff change is credited to one placeholder person, Rahul Sharma (rahul.sharma@saksoft.com), set in `app/models/actor.rb`. Changes through the API are credited to "REST API". Seeds, console changes, contacts recorded by the widget and unsubscribes from an email's link aren't logged.

## Keys and settings

Each project's **Settings** page lists, each with Copy and (except the Project ID) its own Regenerate:

| Key | Public? | Used for |
|---|---|---|
| Project ID | yes | The project's slug; names it in API responses. Never changes. |
| Widget key | yes | `data-key` on the loader `<script>`. |
| Identity secret | **secret** | Signing `userHash` on your server. |
| API key (`hc_sk_…`) | **secret** | `Authorization: Bearer` for the REST API. Settings shows when it was last used. |

Regenerating a key stops the old one at once: update the snippet (widget key) or your servers (identity secret, API key).

## REST API

For your servers, never browsers. Base URL `https://HELP_CENTER_HOST/api/v1`, with `Authorization: Bearer <API key>` on every request; JSON in and out; 300 requests a minute. Responses are `{ "data": … }` (lists add `"meta": { page, per_page, total_pages, total_count }`), errors `{ "error": { "status", "message", "details" } }`. It keeps working while the project is disabled.

| Endpoint | |
|---|---|
| `GET /project` | The project the key belongs to |
| `GET /collections` | Collections with their published article counts |
| `GET /articles` | Paged; `status` (default `published`, or `draft`, `archived`, `all`), `collection`, `roles`, `page`, `per_page` (≤ 100) |
| `GET /articles/:id` | One article with `body_html` and `body_text` |
| `GET /articles/search?q=` | The bot's search; `roles` adds role-only articles |
| `POST /contact_requests` | `{ "contact_request": { name, email, message, page_url } }`, emailed like the widget's form |
| `GET /nps_surveys`, `GET /nps_surveys/:id` | NPS surveys with their results |
| `GET /nps_surveys/:id/responses` | A survey's answers; `group`, `comments=1` |
| `GET /contacts`, `GET /contacts/:id` | Contacts; `user_id`, `email` filters |
| `POST /contacts` | `{ "contact": { user_id, name, email, roles, unsubscribed } }`; creates, or updates the contact with that `user_id` |
| `PATCH/DELETE /contacts/:id` | Change (only the fields sent) or delete a contact |
| `GET/POST /popups`, `GET/PATCH/DELETE /popups/:id` | `{ "popup": { title, body, footer_text, link_url, link_label, audience, roles, frequency, max_views, starts_at, ends_at, active } }` |

The Integration page has examples in curl, JavaScript, Python, Ruby, PHP, Java, C# and Go.

## How search works

`Articles::SearchQuery` searches a project's published articles. It tries three passes and stops at the first one that finds anything:

1. **Every term** (`websearch_to_tsquery`), ranked with `ts_rank_cd`. The title has weight A, the summary B and the body C.
2. **Any term**, because questions contain words no article does ("how do I…").
3. **Trigram similarity on titles**, so a typo still finds something. This pass needs at least 4 letters.

The widget bot uses it, and every question is logged. Questions that found nothing appear in the project report as "articles worth writing next".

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

`.claude/` holds project skills (`/change-workflow`, `/rewrite-migrations`, `/coverage-check`, `/run-app`, `/add-resource`, `/widget-work`, `/search-tuning`, `/update-claude-docs`, `/commit`, `/portal-integration`, `/rest-api`) and agents (`spec-writer`, `rails-reviewer`, `security-reviewer`, `ui-checker`).

There are also hooks: one runs rubocop on edited Ruby files, and another flags code changes made without a matching docs update.

Useful scripts:

```sh
.claude/skills/run-app/scripts/servers.sh start|stop|status             # app on :3100 (leaves a running bin/dev alone)
bundle exec ruby .claude/skills/run-app/scripts/widget_smoke.rb          # real embed path in headless Chrome
bundle exec ruby .claude/skills/run-app/scripts/screenshots.rb / /projects/oneview /projects/oneview/report
ruby .claude/skills/coverage-check/scripts/uncovered.rb app/services     # uncovered lines/branches
```

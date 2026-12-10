---
name: widget-work
description: Rules and checklist for changing the help-center embeddable widget - the iframe app under app/controllers/widget and app/views/widget, its cookie-less signed-token session, CSP frame-ancestors, Turbo Stream bot replies, and the vanilla-JS loader at public/widget/v1/loader.js. Use for any change to the widget, the bot, the contact form or the embed snippet.
---

# Working on the widget

## How it fits together
- **Host page.** It includes `<script src=".../widget/v1/loader.js" data-key=KEY data-color=#hex async>`. Optional calls are `HelpCenter("identify", {userId, name, email, userHash})`, `open` and `close`.
- **`public/widget/v1/loader.js`**, in vanilla ES5-style JS:
  - It renders the launcher and panel inside a **shadow root**, so host CSS can't reach them.
  - It keeps the visitor id in host `localStorage` as `hc_visitor_<key>`.
  - It builds the iframe lazily: `/widget/<key>?visitor=&path=&user_id=&name=&email=&user_hash=`.
  - It reloads the iframe when that URL changes, which happens when the host page navigates or a visitor is identified.
  - It re-mounts on `turbo:load`/`turbolinks:load`, and the panel is full screen at 480px wide or narrower.
  - It checks for a popup on every page view (see **Popups** below). Specs that look for the messenger iframe use `.panel iframe`, because the popup iframe can be in the shadow root too.
- **`Widget::BaseController`:**
  - It is **cookie-less**, because third-party iframes lose cookies. The visitor travels in a signed `token` param (`WidgetSession`), which `default_url_options` adds to every widget URL along with `path`.
  - `skip_forgery_protection` plus `protect_against_forgery? = false` means forms carry no CSRF token and no session cookie is ever set.
  - CSP is `frame-ancestors <project.allowed_origins>`, or `'none'` when the list is empty, and `X-Frame-Options` is removed.
  - The `content_security_policy` block is declared **before** `before_action :set_project`. `set_project` renders `widget/unavailable` for a disabled project (`projects.enabled = false`), and that halts the chain: callbacks declared later, and `after_action :allow_framing`, never run, so it calls `allow_framing` itself.
- **Tabs.** `Project#widget_tabs` (array column with a check constraint, default all four, at least one) picks the tabs, in `Project::WIDGET_TABS` order: Home (`homes#show`), Ask AI (`conversations#show`), Articles (`articles#index`) and Support (`chats#show`, the live chat). Staff tick them on the project form, including the copy form.
  - `BaseController::TAB_ROUTES` and `widget_tab_path(tab)` map each tab to its path. `TAB_CONTROLLERS` and `current_widget_tab` give the tab bar its current item. The bar shows only enabled tabs, and none when only one is left.
  - `requires_tab "ask"` (and the others) 404s a switched-off tab's actions: messages and resolutions with Ask AI, `articles#index` with Articles, and contact requests with Support. `articles#show` stays open because the bot's answers link to it.
  - With Home off, the widget root redirects to the first enabled tab.
  - Views hide links to switched-off tabs: the home shortcuts, "Contact the team" on articles, and both contact offers in bot replies. Check `@project.widget_tab?`.
  - Ask AI is the AI agent when `project.ai_agent&.enabled?`, else article suggestions (see the `ai-agent` skill).
- **The bot.** `Widget::AnswerQuestion` saves the question, then replies with a pending `ai` message (AI agent on: `AiAnswerJob` streams it in, see `ai-agent`) or `Widget::SuggestArticles` (article search). Pass `user_id:` only for a verified session. Replies are Turbo Streams: `messages/create.turbo_stream.erb` removes `#resolution_prompt` and `#greeting`, appends the question and the reply to `#messages`, and replaces `#message_form`.
- **Identity.** `Widget::VerifyIdentity` checks `HMAC-SHA256(identity_secret, user_id)`, or of `"user_id|role,role"` (keys normalized and sorted) when the loader sends `roles`. Roles are kept in `WidgetSession` only when that verifies. A user id containing `|` never verifies, and role params that aren't valid `Role::KEY_FORMAT` keys are dropped, so the signed string stays unambiguous.
- **Popups.** `Popup` (staff: `Projects::PopupsController`, sidebar "Popups") is an announcement shown over host pages, not inside the messenger.
  - On start and on every `turbo:load`/`turbolinks:load` with a new `location.href`, the loader puts a hidden iframe (`.popup-layer` in the shadow root) at `/widget/<key>/popup` with the same identity params as the messenger. `Widget::PopupsController` runs `Widget::ShowPopup`: the newest `live` popup, `visible_to` the session's roles, `due_for(session.viewer_key)`. That service records the view (`PopupView.record`, an atomic upsert), so a view is counted when the page is served, not when it's closed.
  - The popup page (layout `widget_popup`, script `app/javascript/widget_popup.js`) posts `{ type: "hc:popup", action }` to the parent: `show` (with `height` and `title`), `resize`, `close` (the X or Escape) or `none`. The loader trusts a message only if `event.source` is the popup iframe's window and `event.origin` is the help center's. `none`/`close` remove the layer; a backdrop click or Escape on the host page also closes it. Nothing in these messages may be secret, because they are posted to `*`.
  - The rich-text body renders inside the iframe, never in the host page's DOM. Keep it that way: don't send popup HTML to the loader. The popup iframe is sandboxed (scripts, same origin and popups only), and the popup page is rate limited (120/min) because each request records a view.
  - A disabled project's popup page renders empty (`set_project` is overridden there), not the unavailable page. Frequency: `once` (1 view), `limited` (`max_views`, 2 to 50) or `always`, counted per `WidgetSession#viewer_key` (`user:<id>` when verified, else `visitor:<token>`).
- **Support tab = live chat.** `Widget::ChatsController#show` shows `current_chat` (Widget::BaseController: the viewer's newest chat if open or closed within `Chat::RECENT_WINDOW`), else the start form (`?new=1` after one ended; `?message=` prefills it from the bot). Starting needs an email unless the session is verified. The page subscribes with `turbo_stream_from @chat, :visitor, class: "hidden"` and morphs on refresh; GET marks the team's messages read (`mark_read_by_visitor!`). Only the text box is `data-turbo-permanent`. Typing goes over `TypingChannel` with a token signed for this chat and side; never accept a chat id from the client. Visitor-side controllers find the chat by `viewer: @widget_session.viewer_key`, never by an id param. Rate limits: start 10 per 10 minutes, messages 30 a minute.
- **Contacts.** `Widget::BaseController#set_widget_session` calls `Contacts::Track` whenever it starts a session (no `token` param: the first request of each widget or popup iframe, so once per host page view). It upserts a `Contact` only for a **verified** session (`userHash` checked): `external_id` = user id, the name (a blank one keeps the old), the email **only if the contact has none** (it isn't signed, and emails go there; an invalid one is dropped), `role_keys` only when the session has some, and `last_seen_at`. Never track unverified visitors: anyone could then create or overwrite contacts that staff email. Requests that carry a token don't track again.
- **NPS surveys** share the popup iframe: `Widget::PopupsController#show` asks `ShowPopup`, then, only if no popup is due, `ShowSurvey` (live, `visible_to` the session's roles, `due_for`, `unanswered_by` the viewer). The survey card (`widget/nps_surveys/_card`) says `data-placement="corner"`; `widget_popup.js` passes `placement` with `show`, and the loader then shows a corner card with no backdrop and doesn't take focus. Its forms post to `Widget::NpsResponsesController` (rate limited, 20 a minute) without Turbo (`data-turbo: false`), so each step is a new page in the iframe; that's why the popup iframe's sandbox includes `allow-forms`. The thank-you step closes itself (`data-auto-close`).
- **Roles.** Every widget lookup of articles goes through `visible_articles` (published plus `Article.visible_to(@widget_session.roles)`), and the bot passes `roles:` to the search. A new widget page that shows articles must do the same, or restricted articles leak. `OpenConversation` always writes `external_user_id` and `identity_verified` together.

## Rules
- Never add anything that needs a cookie or session in widget controllers: no `session[]`, `flash`, `cookies` or CSRF meta. Request specs assert that there is no `Set-Cookie`.
- Every widget link or form must go through Rails URL helpers, so the token and path are carried along. Never hand-write `/widget/...` URLs in views.
- **POST forms inside Turbo** must respond either with a turbo_stream or with a redirect. A 200 HTML response to a Turbo form submission is silently dropped. Responses that render a form with errors use `:unprocessable_content`.
- Adding a widget page means mapping its controller in `TAB_CONTROLLERS` (if it belongs to a tab) and gating it with `requires_tab`.
- The home page's ask box posts to `widget_conversation_messages_path(format: :html)`, which makes the controller redirect into the thread.
- Thread layout: the scroller is `flex flex-col-reverse overflow-y-auto`, so it stays scrolled to the bottom without JS. Keep a single child `<ol id="messages">`. Messages carry `data-role="visitor|bot|ai"`; specs select on that, not on classes. The bot/AI avatar (`widget/messages/_avatar`) and the Home header show the project's logo when it has one; its URL comes from `project_logo_path`, never `url_for`, which would add the visitor's token. Ask AI conversations are found by `viewer: @widget_session.viewer_key`, never by the browser's visitor token alone (a verified user's thread holds their account data). The Ask AI page subscribes to `AiAgent.stream_for(@project, @widget_session.viewer_key)` and morphs on refresh; its text box is `data-turbo-permanent` with `data-chat-input` (chat_live.js clears it once sent).
- Styles are Tailwind utilities in `app/views/widget/` and `layouts/widget.html.erb`, built from `app/assets/tailwind/application.css`:
  - Use the brand colours: `bg-brand`, `text-brand-ink` (higher-contrast text, lifted in dark mode), and `bg-brand/10` for tints. They read the inline `--brand` that `brand_style` puts on `body`.
  - Shared controls are `btn btn-brand` and `widget-input`. Surfaces are `widget-card` (white panel on the grey page), `widget-row` (a tappable row inside one, split with `divide-y`) and `widget-tile` (the tinted icon square).
  - Icons are inline SVGs from `widget_icon(name, classes)` (`WidgetHelper::WIDGET_ICONS`); each widget tab needs one, as the tab bar shows it.
  - The layout's title bar shows `content_for :heading` (default: the project name) and a back button when a view sets `content_for :back`. Home sets `content_for :hero` instead: its brand-gradient greeting replaces the title bar, and its cards overlap the fade.
  - Every surface needs a `dark:` variant.
  - Add `motion-reduce:` to transitions.
  - Use CSS before JS (e.g. `<details>` with `group-open:` for collections).
- Changing **loader.js** changes the contract with host sites. Keep the attribute and command names stable, keep it dependency-free, and update the README "Embedding the widget" section and the snippet in `app/views/projects/show.html.erb`. Its own inline CSS (in the shadow root) is plain CSS, not Tailwind, because it runs on host sites.

## Verify
1. Request specs under `spec/requests/widget/`:
   - CSP, no X-Frame-Options and no cookies
   - a bad token or another project's token starts a new session
   - a 404 for an unknown widget key
   - a 404 for each tab when it's switched off, and its links hidden elsewhere
   - turbo_stream and html variants
2. System specs:
   - `spec/system/widget_spec.rb`: the iframe app.
   - `spec/system/widget_embed_spec.rb`: the real loader, injected into a page of the app, using the shadow root and `within_frame`.
3. **The real embed path:** run `servers.sh start` (or use your running `bin/dev`), then `bundle exec ruby .claude/skills/run-app/scripts/widget_smoke.rb`. It injects the snippet into a page of the app. All checks must PASS. Then look at `tmp/screenshots/widget_desktop.png` and `widget_mobile.png`.
4. For security-sensitive changes (token, CSP, identity, HMAC, contact form), ask the `security-reviewer` agent to review the diff.

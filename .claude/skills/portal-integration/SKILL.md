---
name: portal-integration
description: How the exhibitor portal (separate repo at /Users/rahulsharma/saksoft/exhibitor-portal) embeds the help-center widget - hardcoded settings in HelpCenterHelper, the layout partial, HMAC identity - and what to check when changing either side. Only when the user asks about the portal integration or a change touches the identify payload, loader URL or HMAC.
disable-model-invocation: true
---

# Exhibitor portal integration

The portal is **another repository** (`/Users/rahulsharma/saksoft/exhibitor-portal`, Rails 7.2, Ruby 3.3.10, runs on :5000). Read its `.claude/CLAUDE.md` before touching it; its rules win inside it:
- 100% coverage of every file you touch
- ENV only for config, except that the user has had the help-center settings hardcoded for now
- CSS before JavaScript
- never commit without the user's explicit yes

The portal side lives on the branch `feature/help-center-widget`, made from `staging-branch`. Never commit or push there without the user's explicit yes.

## How it is wired (portal side)

| Piece | What it does |
|---|---|
| `app/helpers/help_center_helper.rb` | Hardcoded constants `HELP_CENTER_URL` (`http://localhost:3100`), `WIDGET_KEY` and `IDENTITY_SECRET`, from this app's OneView project (the user asked for no ENV for now). `help_center_loader_url`, `help_center_widget_key`, and `help_center_identity(user)` → `{ userId, name, email, roles, userHash }`. `roles` is `[user.role]` (the portal's `User::ROLES` value, matching the help center's OneView role keys), and `userHash = OpenSSL::HMAC.hexdigest("SHA256", IDENTITY_SECRET, "<id>|<role>")`, or of just the id when the user has no role. |
| `app/views/layouts/_help_center.html.erb` | The `HelpCenter` queue stub, `HelpCenter("identify", …)` for `current_user` (`json_escape`d), and the async loader `<script data-key data-color>`. Always renders. |
| `layouts/v2.html.erb`, `layouts/profile.html.erb` | Render the partial just before `</body>`. V2 passes the event's `primary_color` as the launcher colour; profile passes the default green. |
| Specs | `spec/helpers/help_center_helper_spec.rb`, `spec/views/layouts/_help_center.html.erb_spec.rb`, `spec/requests/v2/help_center_widget_spec.rb`. |
| Docs | The portal README, under "Environment configuration". |

The identity secret is in the portal's source, and that repo has a remote, so it must not be pushed. Moving the three values back to ENV (`HELP_CENTER_URL`, `HELP_CENTER_WIDGET_KEY`, `HELP_CENTER_IDENTITY_SECRET`) is the fix before any shared or deployed use. When this app is reseeded or the key is rotated, copy the new values into the constants: helpers reload in development, so no restart is needed.

Things that were checked and need no change:
- The portal sends no CSP: `config/initializers/content_security_policy.rb` is all comments. If one is added, `script-src` and `frame-src` must allow `HELP_CENTER_URL`.
- The page tour is a modal `<dialog>` in the top layer, so it covers the launcher, and the "?" button is in the topbar, away from the bottom-right launcher.
- The old `ChatWidget` model is only listed on a CSR events screen and isn't rendered on V2 pages, so there's no second chat bubble.

## Help-center side
- The OneView project's **Allowed origins** must include the portal's origin. `http://localhost:5000` is seeded; production origins get added when it's deployed.
- Regenerating the widget key or identity secret on the project's Settings page, or rebuilding and reseeding the dev database, breaks the portal until the helper's constants get the new values.
- Changing the identify payload, the HMAC or the loader path here means changing `HelpCenterHelper` and its specs in the portal too.
- The portal's signed-in users become **contacts** in the help center (Contacts tab) with no portal change: each page's verified `identify` upserts the user's name and role, and their email the first time (`Contacts::Track` never overwrites an email from the widget: it isn't signed), and the Emails tab sends to them. A portal user who changes their email keeps the old one here until the portal (or someone) updates it through `PATCH /api/v1/contacts/:id`. Dropping `name` or `email` from `help_center_identity` keeps the last values; a user whose email is missing can't be emailed. Contacts are keyed by the portal's user id, so changing what `userId` sends creates new contacts.
- `staging-branch` (and so `feature/help-center-widget`) has no portal articles launcher. The older `chatbot` branch has one (`components/v2/shared/help/mountHelpCenter.jsx`, a book-icon launcher in the same corner): if it is ever merged in, it must skip mounting when the help center's loader `<script>` is on the page (`chatWidgetOnPage`, plus its jest test, kept in a portal stash named "help center: mountHelpCenter jest test"), or the two launchers stack.
- The widget's Support tab is a live chat answered in the help center's Inbox. Signed-in portal users chat straight away, named and verified, since the portal's identify already signs them; their chats follow them across devices (keyed by the user id).
- Popups (the help center's Popups tab) appear in the portal with no portal change: the loader asks for one on each page view. They depend on the portal's `identify` running before the loader (the partial's order), so a popup for some roles finds the signed-in user's role.

## Verifying
1. Both apps running: `bin/dev` here and the portal on :5000.
2. Sign in to the portal and open any V2 page. The launcher shows bottom-right in the event colour.
3. Ask a question. In the help center, open OneView → Report → the conversation. It should name the user and show **Verified**.
4. Portal specs:
   ```sh
   cd /Users/rahulsharma/saksoft/exhibitor-portal && bundle exec rspec spec/helpers/help_center_helper_spec.rb spec/views/layouts spec/requests/v2
   ```
5. Here: `bin/rails runner` can confirm that the HMAC both sides compute matches `Widget::VerifyIdentity.user_hash`.

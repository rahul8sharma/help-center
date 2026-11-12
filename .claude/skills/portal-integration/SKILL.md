---
name: portal-integration
description: Plan and carry out embedding the help-center widget in the exhibitor portal (a separate repo at /Users/rahulsharma/saksoft/exhibitor-portal), with ENV-driven config and server-side identity verification. Only when the user explicitly asks for the portal integration.
disable-model-invocation: true
---

# Portal integration (separate repo; only with the user's go-ahead)

This is HANDOFF.md's last step. It changes **another repository**: `/Users/rahulsharma/saksoft/exhibitor-portal`, which runs on :5000. Read that repo's own CLAUDE.md first and follow its rules: specs, coverage and commit policy. Its rules win inside it.

## Goal
Every V2 page of the portal shows the help-center launcher, and the visitor is identified and verified, so staff see who asked and the conversation is marked **Verified**.

## Plan
1. **Config (ENV only, no hard-coded values):**
   - `HELP_CENTER_URL`, e.g. `http://localhost:3100`
   - `HELP_CENTER_WIDGET_KEY`, the OneView widget key printed by `bin/rails db:seed` here
   - `HELP_CENTER_IDENTITY_SECRET`, from the OneView project page in the help center (under "Identity secret")

   When the URL or key is blank, render nothing.
2. **Helper in the portal**, e.g. `HelpCenterHelper`:
   - `help_center_enabled?`
   - `help_center_user_hash(user)` = `OpenSSL::HMAC.hexdigest("SHA256", ENV.fetch("HELP_CENTER_IDENTITY_SECRET"), user.id.to_s)`

   The helper needs specs at the portal's coverage bar.
3. **Partial** rendered just before `</body>` in the V2 layouts. Find them first; they were last seen as `app/views/layouts/v2.html.erb` and `profile.html.erb`. The partial contains:
   - the loader `<script src="#{HELP_CENTER_URL}/widget/v1/loader.js" data-key=… data-color=… async>`
   - the `HelpCenter` queue stub and `HelpCenter("identify", { userId, name, email, userHash })` for the signed-in user
4. **Avoid the "?" page-tour button.** It sits in the topbar (`app/views/layouts/_profile_topbar.html.erb`), while the launcher is fixed bottom-right with a z-index of 2147483000. Check they don't overlap on desktop or mobile. Also check that the tour's overlay doesn't sit under or over the widget panel in a broken way.
5. **Portal CSP.** If the portal sends a Content-Security-Policy:
   - `script-src` must allow `HELP_CENTER_URL`.
   - `frame-src` (or `child-src`) must allow `HELP_CENTER_URL` too.
6. **Help-center side.** The OneView project's allowed origins must include the portal's origin (`http://localhost:5000` is already seeded). Production origins get added later.
7. **Verify:**
   - Run both apps and log into the portal.
   - Open the launcher: it should show suggestions for the current `/v2/...` page.
   - Ask a question, then check the conversation in the help center's project report shows the user as Verified.
   - Run the portal's suite.
8. Update docs in both repos. Here, delete HANDOFF.md, since this was its last step. Then ask before committing in **each** repo, separately.

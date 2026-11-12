---
name: rest-api
description: How the help-center REST API (/api/v1, Bearer API key per project) is built - auth, JSON shapes, errors, paging, serializers - and how to add or change an endpoint together with the Integration page's code samples. Use for any change to app/controllers/api, app/serializers, IntegrationGuide or the project keys.
---

# REST API (help-center)

## How it works
- `Api::V1::BaseController < ActionController::API`. No cookies, sessions or CSRF; only JSON.
  - `authenticate`: `Authorization: Bearer <key>` → `Project.find_by_api_key` (keys start `hc_sk_`, stored with deterministic Active Record encryption so they can be looked up). Sets `@project` and calls `record_api_use!` (at most one write a minute). Failure is a JSON 401.
  - Every lookup goes through `@project`, so another project's records are 404 (`rescue_from RecordNotFound`).
  - `ParameterMissing` and `BadRequest` are JSON 400s. Validation failures use `render_invalid(record)`: 422 with `details` from `errors.to_hash`.
  - `rate_limit` 300 a minute. The API works while the project is disabled (that only stops the widget).
  - `render_page(relation) { |record| … }`: `{ data:, meta: { page, per_page, total_pages, total_count } }`, `per_page` 1 to 100 (default 25), using `Pagination`.
  - `role_keys(value)`: a comma-separated string or an array, normalised like the widget's (`Widget::VerifyIdentity.normalize_roles`).
- JSON shapes live in `app/serializers/` as `XSerializer.call(record, …)` returning hashes. Records are identified by slug where they have one (`id` = slug for projects, collections and articles), else by id. Rich text goes out through `RichTextHtml` (the content only, sanitized) and never as Action Text's rendered layout.
- Writes take a root key (`{ "popup": { … } }`, `{ "contact_request": { … } }`), read with `params.expect`, except popups: there `popup_attributes` checks the root is a non-empty object and `permit`s, so a change of roles alone is accepted. Roles are given by key, as an array or a comma-separated string, and must exist in the project (unknown keys are a 422).
- Routes are `except: %i[new edit]`, and a catch-all (`Api::V1::MissingController`) answers any other `/api/v1` path with a JSON 404 after the key check. Updates go through `update`, one transaction, so a rejected update leaves join rows alone.

## Endpoints today
project, collections, articles (index, show, search), contact_requests (create), popups (CRUD), nps_surveys (index, show, with results from `NpsSurveys::ResultsQuery`) and their responses (index), and contacts (CRUD, `ContactSerializer`). `POST /contacts` upserts by `user_id` (201 when new, 200 when it updated one), so servers can sync users without a lookup; `roles` are stored as given (normalized keys, not checked against the Roles tab, like the widget's), and `unsubscribed` true/false sets or clears `unsubscribed_at`. Like popups, contacts read their root with a non-empty-object check and `permit` (`contact_params`), so `{ "contact": { "roles": [...] } }` alone is accepted. Contact writes are audited as `Actor.api`. Inside `Api::V1`, refer to the query namespace as `::NpsSurveys`, since `Api::V1::NpsSurveys` is the responses controller's module (the same holds in `Projects`).

## Adding or changing an endpoint
1. Route under `namespace :api … namespace :v1` in `config/routes.rb`; controller in `app/controllers/api/v1/` inheriting `BaseController`; reuse services (`ContactRequests::Create`, `Articles::SearchQuery`).
2. A serializer for any new shape.
3. Request specs under `spec/requests/api/v1/`: 401 without and with a wrong key, another project's record 404, validation 422, paging, no `Set-Cookie`.
4. Document it in three places: `IntegrationGuide::ENDPOINTS` (the Integration page's endpoint list, curl built automatically), the README "REST API" table, and the endpoint list in CLAUDE.md if the set of resources changed.

## Integration page code samples (`IntegrationGuide`)
- Templates are plain heredocs with `{{BASE_URL}}`, `{{WIDGET_KEY}}` and `{{COLOR}}`, filled by `fill`. **Never put a secret in a sample**: server code reads `HELP_CENTER_IDENTITY_SECRET` and `HELP_CENTER_API_KEY` from the environment. A spec asserts no secret appears.
- The `USER_HASH` snippets must produce exactly `Widget::VerifyIdentity.user_hash`: the user ID alone, or `"<id>|<keys>"` with role keys trimmed, lowercased, de-duplicated, sorted and comma-joined. When changing one, run it against `VerifyIdentity` with mixed-case, padded and duplicated roles (Ruby, Node and Python are installed; PHP, Java, C# and Go aren't, so review those by hand).
- Language tabs are CSS-only (`.code-tabs`): at most 8 languages per sample; add an `nth-child` rule in `application.css` for more.

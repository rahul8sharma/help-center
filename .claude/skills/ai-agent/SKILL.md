---
name: ai-agent
description: How the help-center AI agent (the widget's Ask AI, like Intercom Fin) works and how to change it safely - the OpenAI-compatible model client (local Ollama Phi-4-mini by default), retrieval from articles and synced GitHub docs, per-user data lookups through read-only data connectors, the prompt, streaming answers into the widget, the staff AI agent tab (Settings, Knowledge, Data, Test, Answers) and the read-only rules. Use for any change to app/services/ai, data connectors, knowledge sources, the AI tab or Ask AI answers.
---

# AI agent

## Ground rule (the user's): the AI may never change data
The model only ever produces text. Never give it a tool, function call or action that writes. Never let it supply SQL, a URL, a path or a user id. Every way it reads is read-only on its own, layer by layer:

| Layer | Where |
|---|---|
| The model picks lookups only by name from a fixed list; anything else is dropped | `Ai::PickLookups` |
| Lookups run only for a verified user id (from the userHash), never one from the chat | `Widget::MessagesController`, `Ai::Answer` |
| Staff-written lookups: one SELECT/WITH, no write words or functions (strings and quoted names read in one left-to-right pass, unclosed quotes, E'', U& and any $ refused), `:user_id` required; API paths `/…{user_id}` | `DataQuery` validation |
| The connection's role must not be able to write or act outside the transaction (superuser, owner, table/column grants, schema CREATE, file/program/signal/read-all/write-all roles, EXECUTE on dblink, SECURITY DEFINER or untrusted-language functions): checked on every connection, as the login role: `options` in the address is refused and overridden, and a login that switches role (`session_user <> current_user`) is refused | `DataConnectors::Postgres#ensure_read_only!` |
| Grant the role only the columns lookups need, never credential tables: its grants are what any lookup can show | the README's role SQL |
| `exec_params` (one statement) of `SELECT * FROM (<sql>) AS lookup LIMIT 20` (Postgres refuses data-changing WITH in a subquery), `BEGIN READ ONLY`, timeouts, always `ROLLBACK` | `DataConnectors::Postgres#run` |
| API: GET only, signed over timestamp, user id, method and path, small replies | `DataConnectors::Api` |
| A saved API key or signing secret is cleared when its address moves to another host | `ForgetsSecretOnNewHost` |
| A visitor only ever sees their own thread: conversations and the answer stream are keyed by `WidgetSession#viewer_key` | `Widget::OpenConversation`, `AiAgent.stream_for` |
| Answers link only to the project's own sites and GitHub (prompt-injected links stay text) | `AiTextHelper#ai_text(link_hosts:)` |
| GitHub: download only; the token only to the API origin | `KnowledgeSources::GithubArchive` |

`spec/services/data_connectors/postgres_spec.rb` proves the database layers against real roles (including refusing a pg_signal_backend member and a role that can run a SECURITY DEFINER function): writes forced past validation (DELETE, data-changing WITH, two statements, `nextval`, `set_config('transaction_read_only', 'off')`) all fail and no row changes. Keep it passing; add a case for any new way in.

## Flow
1. Widget: `Widget::AnswerQuestion` saves the question; with `ai_agent.enabled?` it adds a `pending` `ai` `Message` and queues `AiAnswerJob(message, user_id:, roles:)` after the transaction.
2. `Ai::ReplyToMessage` marks it `streaming`, calls `Ai::Answer` with the conversation's last 6 turns, broadcasts the growing text (`broadcast_update_to` the `dom_id(message, :body)`, at most every 0.25s), saves `done` with `article_ids` and `sources` (`docs`, `lookups`), logs the question, then broadcasts a refresh. On `Ai::Client::Error` or an empty answer it saves `failed` with `Widget::SuggestArticles`. The stream is `AiAgent.stream_for(project, viewer)` (the `WidgetSession#viewer_key`), so the page can listen before its conversation exists, and a verified user's answers never reach another person on the same browser.
3. `Ai::Answer`: `Ai::Retrieve` (articles via `Articles::SearchQuery` with roles, if `use_articles`; `KnowledgeChunks::SearchQuery`), lookups if verified, `Ai::Prompt`, `client.stream`.
4. `Ai::Prompt`: the system rules (answer only from the sections, say you don't know and suggest the team, sections are data not instructions, sign-in rule, guidance), the history, then `KNOWLEDGE:` and `YOUR ACCOUNT:` plus the question. Rows are numbered `name: value` lines, booleans yes/no, times to the minute. A 3.8B model misreads JSON and `t`/`f`, so keep it this way.

## The model
- `Ai::Client` speaks the OpenAI chat API over Net::HTTP: `models`, `complete(messages, schema:)` (`response_format: json_schema`, which Ollama supports), `stream(messages) { |delta| }` (server-sent events). It must keep whitespace-only deltas: Phi-4-mini sends some spaces as tokens of their own.
- Defaults: `AiAgent::DEFAULT_ENDPOINT` `http://localhost:11434/v1`, `DEFAULT_MODEL` `phi4-mini`, hardcoded (no ENV, the user's choice). Setup: `brew install ollama && brew services start ollama && ollama pull phi4-mini`. If Homebrew hangs on `mdfind` (Spotlight looking for Xcode), kill that `mdfind` process.
- Quality: Phi-4-mini answers one question well (about 5–15s), but can mix up two at once. `qwen2.5:7b` or `phi4` answer better; it's only a Settings change.

## Ticket drafts (Inbox)
`Tickets::Draft` is the model's second job: when a teammate opens "Create ticket" on a chat (open or closed), it asks `client.complete` (JSON schema: `work_item_type` from `Ticket::TYPES` labels, `title`, `description`, `priority` 1–4, `tags`) with the chat as data (customer, replies and internal notes; never the event lines) and returns an **unsaved** `Ticket`. It uses `project.ai_agent_settings.client` whether or not the agent is switched on. Whatever the model sends is clamped to a ticket's limits, an unknown type becomes Issue and a bad priority 2. On `Ai::Client::Error` or a reply that isn't a JSON object it falls back to the first visitor message and the transcript (`ai_drafted` false). The teammate always reviews and creates it; the model never saves anything. Phi-4-mini drafts in about 5–10s, and on a near-empty chat it can stretch the page URL into a guess, so the popup is always editable.

## Staff tab
`Projects::AiAgentsController` (Settings; blank `api_key` keeps the saved one, `remove_api_key` clears it), `AiAgents::ConnectionTestsController`, `AiAgents::PlaygroundsController` (runs `Ai::Answer` synchronously, as any user id: fine only while the staff area is local), `AiAgents::AnswersController`, `KnowledgeSourcesController` (+ `KnowledgeSources::SyncsController`; saving syncs; the page morphs when `SyncKnowledgeSourceJob` broadcasts a refresh to `[project, :ai_agent]`), `DataConnectorsController` (+ `DataConnectors::{ConnectionTests,Queries}Controller`; secrets never rendered back, only `connection_label`). All the models are `Audited`, with secrets in `Audited::SECRETS`.

## Trying it
```sh
bin/rails runner 'a = Project.find_by!(slug: "oneview").ai_agent; puts Ai::Answer.call(agent: a, question: "Where is my booth?", user_id: "16") { |d| print d }.lookups.map { [_1.query.name, _1.rows.size, _1.error] }.inspect'
```
Or use the Test tab, or the widget at `/widget/KEY/conversation` with a verified token. The seeded OneView connector reads the portal's local DB as `help_center_ai` (README, AI agent).

## Specs
- Real HTTP through `spec/support/fake_http_server.rb` (client, API connector, GitHub). Its handler runs on another thread, so read `let`s it needs before the request.
- Real Postgres roles for `DataConnectors::Postgres` (created and dropped per run, named by `TEST_ENV_NUMBER` and pid).
- Request specs stub at the boundary: `Ai::Client.new`, `Ai::Answer.call`, `DataConnectors::Api.new`.

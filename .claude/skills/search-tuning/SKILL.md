---
name: search-tuning
description: How help-center article search works (Postgres full-text with weighted generated tsvector, any-term fallback, pg_trgm fuzzy title fallback) and how to change ranking, weights, languages or thresholds safely. Use when results are wrong or missing, the bot answers badly, or the user wants search behaviour changed.
argument-hint: "<query that misbehaves or desired change>"
---

# Search tuning

Search itself uses no AI: everything lives in Postgres. The AI agent (`ai-agent` skill) uses this search to find what it answers from.

## Pieces
- **`articles.search_vector`** is a stored generated `tsvector`. Its expression is defined in `db/migrate/*_create_articles.rb`:
  - title weight **A**, summary **B**, `body_plain` **C**
  - the `english` config
  - a GIN index

  Changing the weights or the config means rewriting that migration and rebuilding the databases (`rewrite-migrations`).
- **`articles.body_plain`** is the Action Text body as plain text, set by `Article#sync_body_plain` before save. The title has a trigram GIN index (`gin_trgm_ops`).
- **`Articles::SearchQuery`** (`app/queries/articles/search_query.rb`) runs three passes and returns the first non-empty one:
  1. `ALL_TERMS`: `websearch_to_tsquery('english', q)`, ranked by `ts_rank_cd`.
  2. `ANY_TERMS`: `plainto_tsquery` with `&` replaced by `|`, wrapped in `to_tsquery('simple', …)`. Postgres rejects a `::tsquery` cast as a FROM item, so the wrap is needed.
  3. Fuzzy: `word_similarity(q, title) >= FUZZY_THRESHOLD` (0.4), only when the query has at least `FUZZY_MIN_LETTERS` (4) letters. The whole condition is sanitized in one `sanitize_sql_array`: interpolating the sanitized query and then binding the threshold made a `?` in the question a placeholder (it raised).
- **Callers:**
  - `Widget::SuggestArticles` (the reply when the AI agent is off or fails, limit 3) and `Ai::Retrieve` (the AI agent's articles, limit 3). Both log the question as a `search_queries` row through `SearchQueries::Record` (the AI's count includes doc sections).
  - `KnowledgeChunks::SearchQuery` searches synced GitHub docs (`knowledge_chunks.search_vector`: heading A, content C) with the same every-term then any-term passes, no fuzzy pass.
  - The report's "Questions with no answer" comes from `SearchQueries::TopTermsQuery` and lists the articles worth writing next.

## Debugging a query
```sh
bin/rails runner 'r = Articles::SearchQuery.new(project: Project.find_by!(slug: "oneview"), query: ARGV[0]).call; r.each { |a| puts [a.title, a.attributes["rank"]].inspect }' "how do I download bill of lading"
bin/rails runner 'puts Article.connection.select_value(Article.sanitize_sql_array([ "select websearch_to_tsquery(?::regconfig, ?)", "english", ARGV[0] ]))' "how do I download bill of lading"
bin/rails runner 'puts Article.connection.select_value(Article.sanitize_sql_array([ "select word_similarity(?, ?)", ARGV[0], ARGV[1] ]))' "bil of ladding" "Downloading your bill of lading"
```

## Changing behaviour
- Make the change in the query object or the migration; keep controllers untouched.
- Every behaviour change needs a spec against **real Postgres** in `spec/queries/articles/search_query_spec.rb`, covering:
  - ranking order
  - which pass fires
  - draft and other-project exclusion
  - the limit
- Re-run the bot end to end (`run-app` → `widget_smoke.rb "<question>"`), and look at the reply in `tmp/screenshots/widget_desktop.png`.
- Update the README "How search works" section if the passes, weights or thresholds change.

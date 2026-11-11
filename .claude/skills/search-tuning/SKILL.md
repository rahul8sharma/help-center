---
name: search-tuning
description: How help-center article search works (Postgres full-text with weighted generated tsvector, any-term fallback, pg_trgm fuzzy title fallback, ts_headline snippets) and how to change ranking, weights, languages, thresholds or snippets safely. Use when results are wrong or missing, the bot answers badly, or the user wants search behaviour changed.
argument-hint: "<query that misbehaves or desired change>"
---

# Search tuning

Search uses no AI or LLM. Everything lives in Postgres.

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
  3. Fuzzy: `word_similarity(q, title) >= FUZZY_THRESHOLD` (0.4), only when the query has at least `FUZZY_MIN_LETTERS` (4) letters.
- **Snippets** come from `ts_headline` on `body_plain`, with matches between ⟦ and ⟧. `ArticlesHelper#search_snippet` splits on those markers and uses `safe_join`, so the text is escaped and the matches are wrapped in `<mark>`. It falls back to `summary`. Never call `html_safe` on a snippet.
- **Callers:**
  - `HelpCenter::SearchesController`: site search, limit 10, logs the search via `SearchQueries::Record`.
  - `Widget::AnswerQuestion`: the bot, limit 3.
  - Both log a `search_queries` row. The admin report's "Searches with no results" comes from `SearchQueries::TopTermsQuery` and lists the articles worth writing next.
- **"Suggested for this page"** isn't search. It is `Articles::SuggestedForPageQuery`, which matches `article_page_rules.like_pattern` with `"/v2/shop*"` turned into `/v2/shop%`.

## Debugging a query
```sh
bin/rails runner 'r = Articles::SearchQuery.new(project: Project.find_by!(slug: "oneview"), query: ARGV[0]).call; r.each { |a| puts [a.title, a.attributes["rank"], a.attributes["snippet"]].inspect }' "how do I download bill of lading"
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
  - snippet markers
- Re-run the bot end to end (`run-app` → `widget_smoke.rb "<question>"`), then check `/oneview/search?q=...` in screenshots.
- Update the README "How search works" section if the passes, weights or thresholds change.

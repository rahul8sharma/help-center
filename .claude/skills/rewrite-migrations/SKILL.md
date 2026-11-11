---
name: rewrite-migrations
description: Change the help-center database schema while the app is local-only by editing the original migration in db/migrate and rebuilding every database (dev, test, test2, test3), instead of adding a new migration. Use for any column, table, index, constraint, FK or enum change.
argument-hint: "<schema change>"
---

# Rewrite migrations (local-only schema changes)

The app has never been deployed and has no shared remote, so the migrations are the schema's source, not its history. Change them in place.

**First check the rule still holds:**
- `git remote -v` prints nothing.
- CLAUDE.md doesn't say the app is deployed.

If either has changed, stop and write a normal additive migration instead. Tell the user why.

## 1. Find the migration that owns the table
```sh
grep -ln "create_table :<table>\|create_table \"<table>\"" db/migrate/*.rb
grep -ln "<table>" db/migrate/*.rb   # FKs, indexes, extensions added elsewhere
```
Migrations in this repo create one table each (`create_users`, `create_projects`, …), plus `enable_pg_trgm`. Keep it that way. Leave the framework-generated `*.active_storage.rb` and `*.action_text.rb` migrations untouched. A brand-new table gets its own new migration file with a timestamp after the last one. A new table is the only reason to add a file.

## 2. Edit it to the final shape
Follow the conventions, and mirror each one in the model:

| DB | Model |
|---|---|
| `null: false` | `validates ... presence` (or `belongs_to` required) |
| `t.references ..., foreign_key: true` (`on_delete:` matches `dependent:`) | `belongs_to` / `has_many dependent:` |
| unique index | `validates ... uniqueness: { scope: }` |
| `t.check_constraint "status IN (...)"` for string enums | `enum :status, {...}, validate: true` |
| `default:` | model default / factory |

- Generated columns (e.g. `articles.search_vector`) are defined in the migration. Change their expression there; the `search-tuning` skill covers the weights.
- Rename a column by renaming it in place. Then rename it everywhere: model, views, strong params, factories, specs, seeds, README.

## 3. Rebuild every database
```sh
bin/rails db:drop db:create db:migrate db:seed          # dev; regenerates db/schema.rb
RAILS_ENV=test bin/rails db:drop db:create db:schema:load
for n in 2 3; do TEST_ENV_NUMBER=$n RAILS_ENV=test bin/rails db:drop db:create db:schema:load; done
```
- Close anything holding a connection first: `.claude/skills/run-app/scripts/servers.sh stop`. Otherwise `db:drop` fails with "database is being accessed by other users".
- The test2 and test3 databases only exist if they were created earlier. Skip any that `db:drop` reports missing.
- Never touch the exhibitor portal's databases.

## 4. Check
```sh
git diff db/schema.rb        # only the intended change? (no stray tables or extensions)
bin/rails db:migrate:status  # all "up", no orphan versions
bin/rails runner 'p <Model>.column_names'
```
Then continue with the `change-workflow` steps: code, specs, the full suite, docs, and an offered commit. Seeds must still run cleanly twice (`bin/rails db:seed` is idempotent).

## Report to the user
Name the migration files you edited, the databases you rebuilt, and the fact that dev data was reseeded. Any hand-made dev data was lost, so say that.

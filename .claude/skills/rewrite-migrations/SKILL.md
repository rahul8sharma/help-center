---
name: rewrite-migrations
description: Change the help-center database schema while the app is local-only by editing the original migration in db/migrate and rebuilding every database (dev, test, test2, test3), instead of adding a new migration. Use for any column, table, index, constraint, FK or enum change, including removing tables or columns.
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
grep -ln "create_table :<table>" db/migrate/*.rb
grep -ln "<table>" db/migrate/*.rb   # FKs, indexes, extensions added elsewhere
```
Each migration in this repo creates one table (`create_projects`, `create_articles`, …), plus `enable_pg_trgm`. Leave the framework-generated `*.active_storage.rb` and `*.action_text.rb` migrations untouched.

- **A new table** gets its own new file, with a timestamp after the last one.
- **A table you no longer need:** delete its migration file with `git rm`, along with any FK or `t.references` to it in other migrations.

## 2. Edit it to the final shape
Follow the conventions, and mirror each one in the model:

| DB | Model |
|---|---|
| `null: false` | `validates ... presence` (or `belongs_to` required) |
| `t.references ..., foreign_key: true` (`on_delete:` matches `dependent:`) | `belongs_to` / `has_many dependent:` |
| unique index | `validates ... uniqueness: { scope: }` |
| `add_check_constraint "status IN (...)"` for string enums | `enum :status, {...}, validate: true` |
| `default:` | model default / factory |

- Generated columns (e.g. `articles.search_vector`) are defined in the migration. Change their expression there; the `search-tuning` skill covers the weights.
- Rename or remove a column in place, then everywhere else that names it: model, views, strong params, services, queries, factories, specs, seeds, README.

## 3. Rebuild every database
Stop whatever holds a connection first: `.claude/skills/run-app/scripts/servers.sh stop`. If the user's `bin/dev` is running, ask them to stop it, or `db:drop` fails with "database is being accessed by other users".

```sh
bin/rails db:drop db:create db:migrate db:seed          # development (also drops/creates help_center_test);
                                                        # migrating in development is what rewrites db/schema.rb
RAILS_ENV=test bin/rails db:schema:load
for n in 2 3; do TEST_ENV_NUMBER=$n RAILS_ENV=test bin/rails db:drop db:create db:schema:load; done
```

Known traps:
- `RAILS_ENV=test bin/rails db:migrate` does **not** run the migrations. It loads the existing `schema.rb`, and it doesn't dump the schema afterwards. Regenerate `schema.rb` only by migrating in development.
- If development can't be dropped, migrate a scratch test database from the migrations alone:
  ```sh
  mv db/schema.rb tmp/
  TEST_ENV_NUMBER=2 RAILS_ENV=test bin/rails db:drop db:create db:migrate
  TEST_ENV_NUMBER=2 RAILS_ENV=test bin/rails db:schema:dump
  ```
- `db:schema:load` **doesn't remove tables** that are no longer in the schema. Always `db:drop db:create` before loading.
- The test2 and test3 databases only exist if they were created earlier. Create them the same way.
- Never touch the exhibitor portal's databases.

## 4. Check
```sh
git diff db/schema.rb        # only the intended change? (no stray tables or extensions)
bin/rails db:migrate:status  # all "up", no orphan versions
for s in development: test: test:2 test:3; do TEST_ENV_NUMBER=${s#*:} RAILS_ENV=${s%%:*} bin/rails runner 'puts ActiveRecord::Base.connection.tables.sort.join(" ")'; done
```
Then continue with the `change-workflow` steps: code, specs, the full suite, docs, and an offered commit. Seeds must still run cleanly twice (`bin/rails db:seed` is idempotent).

## Report to the user
Name the migration files you edited or deleted, the databases you rebuilt, and the fact that dev data was reseeded. Any hand-made dev data was lost, and widget keys change on reseed, so say both.

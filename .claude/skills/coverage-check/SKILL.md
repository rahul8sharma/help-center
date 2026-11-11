---
name: coverage-check
description: Run the help-center RSpec suite and find exactly which lines and branches are uncovered per file, to reach the repo's hard rule of 100% line AND branch coverage for every file in app/. Use after any code change, when SimpleCov fails the suite, or when writing specs.
argument-hint: "[spec paths] [app path filters]"
---

# Coverage check

- **Full run:** `bundle exec rspec` fails, with exit status 2, if any file in `app/` drops below 100% line or branch coverage. This is set in `spec/rails_helper.rb` with `coverage(:line|:branch) { minimum 100, per: :file }`.
- **Partial runs** (fewer spec files than exist) don't enforce coverage, so a quick targeted run is fine. The full run is what counts.

## Commands
```sh
bundle exec rspec                                   # full, enforced
bundle exec rspec spec/services/widget              # targeted
ruby .claude/skills/coverage-check/scripts/uncovered.rb                         # every file not at 100%
ruby .claude/skills/coverage-check/scripts/uncovered.rb app/services/widget     # these files, even if at 100%
ruby .claude/skills/coverage-check/scripts/uncovered.rb /path/to/coverage_dir app/models   # other COVERAGE_DIR
```
The script reads `<dir>/.resultset.json` and prints line% and branch% per file, the missed line numbers, and each missed branch, e.g. `missed branch: else (condition [:if, 3, 12, 6, 12, 40])`. The numbers after the type are start line/column and end line/column.

## Parallel runs (agents working at the same time)
Give each run its own database and coverage folder. Create the database first.
```sh
TEST_ENV_NUMBER=2 RAILS_ENV=test bin/rails db:create db:schema:load   # once
TEST_ENV_NUMBER=2 COVERAGE_DIR=/tmp/<scratch>/cov2 bundle exec rspec spec/models
```

## Closing gaps the right way
- **Uncovered guard clause.** Test both the case that hits it and the one that passes through.
- **`&.`, ternaries, `if`/`unless` modifiers.** These are branches. Cover the nil and non-nil sides.
- **A branch that genuinely can't be reached.** Delete the dead code; don't contort a spec. For example, a guard for an ivar that a before_action always sets. Say so in the report.
- **A file that is never loaded,** such as boilerplate. Add a minimal spec that loads it, like `spec/jobs/application_job_spec.rb`.
- **Untested JavaScript.** Views and `public/widget/v1/loader.js` aren't measured by SimpleCov. Cover views through request and system specs, and the loader through `.claude/skills/run-app/scripts/widget_smoke.rb`.

## Conventions (from CLAUDE.md)
- Use `described_class`, and FactoryBot for every record. Never call `Model.create`.
- Use `aggregate_failures`.
- Shared examples and contexts live in `spec/support/` (e.g. `"sluggable"`, `"signed in as an admin"`, `"a published widget project"`).
- Search and query specs hit real Postgres.
- Inject doubles for collaborators (`search:`, `recorder:`, `mailer:`, `clock:`, `verifier:`), and keep one example that uses the real ones.

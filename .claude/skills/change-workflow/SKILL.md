---
name: change-workflow
description: The standing process for ANY change request in the help-center repo (feature, fix, rename, schema change, UI tweak, refactor). Use it whenever the user asks to add, change, remove, rename or fix something. It covers refactoring in place, rewriting migrations instead of adding new ones while the app is local-only, keeping every touched file at 100% line+branch coverage, verifying, updating the Claude files, and asking before committing.
argument-hint: "<what to change>"
---

# Change workflow (help-center)

The user's standing rules for every change:
1. **Refactor freely, in place.** This is a new project that lives only on this machine: nothing is deployed, the repo has no remote, and there are no users or callers to keep compatible. So feel free to refactor or change anything (names, models, tables, routes, UI, structure) whenever it makes the result better, without asking first or keeping the old way around. Rename, move and reshape code so the result reads as if it had been designed that way from the start. Don't leave shims, aliases, deprecated paths or "old_" columns behind.
2. **Rewrite migrations; don't add new ones.** Edit the original `create_*` migration and rebuild the databases (see the `rewrite-migrations` skill). The local-only rule ends once the app is deployed or pushed to a shared remote. Check `git remote -v` and CLAUDE.md before applying it.
3. **Update the Claude files** that the change makes stale: CLAUDE.md, `.claude/skills/*`, `.claude/agents/*`, README. See the `update-claude-docs` skill.
4. **Ask before every commit** (see the `commit` skill). Suggest a commit when a logical unit is finished and green. Never push.
5. **Intercom is the reference for every feature.** When the user asks for a feature, first think about how Intercom does it (Messenger home, help center articles and collections, Fin-style answers, Banners and Posts/announcements, audience targeting, frequency and scheduling, previews, reporting). Match its behaviour and its polish, and propose the pieces the user hasn't named but Intercom has, when they fit the request. Say which you added. Stay within the repo's limits: no login yet; AI only through the AI agent (`ai-agent` skill), which may only read data and never gets a tool that writes.
6. **Every feature reaches the Activity log.** Anything new that staff or the REST API can create, change or delete must be audited: `include Audited` in its model, add it to `AuditEvent::TYPES` and the `audit_events_auditable_type_check` constraint, keep secrets in `Audited::SECRETS` and noise in `Audited::IGNORED`, and make sure the write path runs with `Current.actor` set (`AuditActor` in staff controllers, `Actor.api` in the API). If the feature changes something the log already covers in a new way (a new field, a join, an action worth its own wording), update `AuditEvent#summary` or `extra_audit_changes` so the Activity page still says clearly what happened. Cover the logged event in the feature's request spec. See the add-resource skill's "Audit log" section.

## Steps

1. **Understand.** Ask how Intercom handles this (rule 5), then read the code involved and find every place that depends on it:
   ```sh
   grep -rn "<name>" app config db spec lib public script .claude CLAUDE.md README.md
   ```
   Include views, routes, factories, seeds, the loader JS and docs. If the request is ambiguous in a way that changes the outcome, ask. Otherwise pick the conventional option and say so.
2. **Plan the blast radius.** List the files to change: model, migration, schema, controller, views, CSS, JS, routes, services/queries, the audit log (rule 6), factories, specs, seeds, README, Claude files. Use TaskCreate for anything with more than 3 steps.
3. **Schema first.** If columns, tables, constraints or indexes change, follow `rewrite-migrations`:
   - Edit the original migration.
   - Rebuild dev and all test DBs.
   - Reseed.
   - Make sure the DB constraints mirror the model validations: `null: false`, FKs, unique indexes, and check constraints for enums.
4. **Code.** Follow CLAUDE.md conventions:
   - Skinny controllers, single-purpose services, query objects.
   - `params.expect`. Look records up through `@project`; there is no login or authorization yet.
   - CSS before JavaScript.
   - Rescue the narrowest exception class.
   - Keep comments sparse.

   Remove code the change makes dead instead of keeping it "just in case".
5. **Specs.** Update or add specs so every touched file stays at 100% line AND branch coverage (see `coverage-check`). For larger spec work, delegate to the `spec-writer` agent, giving it the file list.
6. **Verify, all of it:**
   ```sh
   bin/rails zeitwerk:check
   bundle exec rspec            # full run enforces 100% per file
   bin/rubocop
   bin/brakeman --no-pager -q
   ```
   If views, CSS, the widget or `loader.js` changed, also run the `run-app` skill's smoke scripts and look at the screenshots. Request specs can't see layout bugs.
7. **Update the Claude files** (`update-claude-docs`). Do this in the same change, not as a follow-up.
8. **Report and offer a commit.** Summarise:
   - what changed
   - which migrations were rewritten and which DBs were rebuilt
   - check results (exact numbers)
   - which docs were updated

   Then ask whether to commit, using the `commit` skill. Don't commit without a yes for that specific commit.

## Don't
- Don't add a new `db/migrate/*` file to change an existing table while the local-only rule holds.
- Don't keep backwards-compatible aliases, `# deprecated` code or unused columns.
- Don't skip the full suite. Per-file coverage enforcement only runs on full runs.
- Don't `git commit` or `git push` without the user's explicit yes for that commit.

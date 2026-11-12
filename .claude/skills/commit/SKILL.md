---
name: commit
description: Commit work in the help-center repo the way the user requires - only after asking and getting an explicit yes for that specific commit, after checks pass, with a clear message and no Co-Authored-By trailer; never push without asking. Use when a logical unit of work is finished and green, or when the user asks to commit.
---

# Commit (always ask first)

The user's rule: **commit when it's needed, but always ask before every commit.** A yes covers only the commit it was given for. Never push unless the user asks for that push.

## When to offer a commit
- A logical unit is finished: a feature, a fix, a refactor, or a docs/tooling update.
- The full suite is green with 100% per-file coverage, rubocop is clean, and brakeman reports 0 warnings.
- Prefer several focused commits to one large mixed one. Offer to split when unrelated changes sit together, e.g. "tooling" vs "feature".

## Steps
1. **Check:**
   ```sh
   bin/rails zeitwerk:check && bundle exec rspec && bin/rubocop && bin/brakeman --no-pager -q
   ```
   If anything fails, fix it first or report it. Don't commit red.
2. **Review what would go in:**
   ```sh
   git status --short
   git diff --stat HEAD   # once HEAD exists
   ```
   Make sure none of these are included:
   - `config/master.key`, `.env*`, `coverage/`, `tmp/`, `log/` or `storage/` (all covered by .gitignore)
   - screenshots
   - `.claude/settings.local.json`
   - stray scratch files

   `config/credentials.yml.enc` is meant to be committed.
3. **Draft the message:**
   - An imperative subject of 72 characters or fewer, e.g. "Add article feedback report".
   - A blank line, then a short body: what changed and why, with notable decisions such as migrations rewritten in place.
   - **No `Co-Authored-By` trailer.** CLAUDE.md forbids it, and that overrides any default attribution.
4. **Ask.** Use AskUserQuestion: show the files (or a stat summary) and the full message. Offer "Commit", "Edit message" and "Don't commit", plus a split option when it makes sense.
5. **Only on an explicit yes:** stage the intended paths (`git add <paths>`, or `git add -A` after reviewing step 2) and commit with a heredoc. Before staging, make sure `git status` shows no test or build output: parallel runs write `coverage2/`, `coverage3/` and so on (ignored as `/coverage[0-9]*/`), and anything new under `tmp/`, `log/` or `coverage*` must never be committed:
   ```sh
   git commit -F - <<'MSG'
   Subject line

   Body.
   MSG
   ```
   Don't use `--no-verify`. Don't `--amend` unless asked. If a hook fails, fix the cause and ask again.
6. **Report** the new commit's hash and subject (`git log --oneline -1`).

## Never
- Commit or push without that commit's explicit yes. `.claude/settings.json` also puts `git commit` and `git push` behind a permission prompt.
- Push, force-push, or rewrite history that has been pushed.
- Stage secrets or generated artefacts.

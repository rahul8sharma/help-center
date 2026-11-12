---
name: update-claude-docs
description: Keep the help-center's Claude and project docs in sync with the code - CLAUDE.md, .claude/skills/*, .claude/agents/*, .claude/settings.json and README.md. Run as the last step of every change (the user's standing rule), or when the user asks to update docs, skills or agents.
---

# Update the Claude files

The user's standing rule: **every change updates the related Claude files in the same piece of work.** Stale instructions are worse than none, because the next session follows them.

## What to check, by kind of change

| Change | Update |
|---|---|
| New or renamed model, table or column; new constraint | CLAUDE.md "Layout of the app" (if structure changed); `rewrite-migrations` / `search-tuning` if they name it; README if user-facing |
| New controller area, route scope or resource | CLAUDE.md layout section; `add-resource` if the recipe changed |
| Widget, token, CSP, loader.js, embed snippet | `widget-work` skill; README "Embedding the widget"; the snippet in `app/views/projects/show.html.erb` |
| Search passes, weights, thresholds | `search-tuning` skill; README "How search works" |
| New convention, gem, tool, port or command; Tailwind theme or component classes | CLAUDE.md table and conventions; README setup or development sections; `run-app` / `coverage-check` scripts if affected |
| Spec setup, coverage rules, factories, shared contexts | `coverage-check` skill; `spec-writer` agent; CLAUDE.md testing section |
| New repeatable workflow the user had to explain | A new skill in `.claude/skills/<name>/SKILL.md`, plus a line in CLAUDE.md "Claude tooling" |
| New kind of delegated job | A new agent in `.claude/agents/<name>.md`, plus a line in CLAUDE.md "Claude tooling" |
| Permissions or hook behaviour | `.claude/settings.json` (validate with `jq -e . .claude/settings.json`); CLAUDE.md "Claude tooling" |
| Widget identify payload, loader URL or HMAC | The `portal-integration` skill, CLAUDE.md "Exhibitor portal integration", and the portal's `HelpCenterHelper` and README (ask first: it's another repo) |
| A user preference stated as "always", "from now on" or "never" | CLAUDE.md, if it's about this repo. Personal and cross-project preferences go in memory instead. |

## How
1. `git status --short`, and `git diff --stat` when HEAD exists, list what changed in this piece of work.
2. Search the docs for every renamed or removed thing, so no stale name survives:
   ```sh
   grep -rn "<old name>" CLAUDE.md README.md .claude/
   ```
3. Edit the docs so they describe the current state. They aren't a changelog.
4. Keep each doc short and specific. Put commands in a form that can be pasted and run, and verify any you add.
5. Check the skill and agent files are still valid:
   - frontmatter with `name` matching the folder or file name, plus a `description`
   - every script path they name exists
   - `jq -e . .claude/settings.json` passes
6. In the final report, list the doc files you updated, or say plainly that none needed changes and why.

The Stop hook (`.claude/hooks/docs_reminder.sh`) flags a turn where code changed relative to HEAD but no doc file did. Answer it either by updating the docs or by stating that none apply.

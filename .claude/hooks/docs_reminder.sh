#!/usr/bin/env bash
# Stop: when code changed since the last commit but no Claude/doc file did, ask Claude once
# (per distinct code change) to update the related docs or say why none apply.
input=$(cat)
[ "$(jq -r '.stop_hook_active // false' <<<"$input")" = "true" ] && exit 0
root="${CLAUDE_PROJECT_DIR:-$(pwd)}"
cd "$root" || exit 0
git rev-parse --verify -q HEAD >/dev/null || exit 0   # nothing committed yet: no baseline

changed=$( { git diff --name-only HEAD; git ls-files --others --exclude-standard; } | sort -u)
code=$(grep -E '^(app|config|db|lib|public/widget|script|spec/support|spec/factories)/|^Gemfile$' <<<"$changed")
[ -z "$code" ] && exit 0
grep -qE '^(CLAUDE\.md|README\.md|HANDOFF\.md|\.claude/)' <<<"$changed" && exit 0

marker=tmp/claude-docs-check.sha
sha=$( { git diff HEAD -- $code; git ls-files --others --exclude-standard -- $code; } 2>/dev/null | shasum | cut -d' ' -f1)
[ -f "$marker" ] && [ "$(cat "$marker")" = "$sha" ] && exit 0
mkdir -p tmp && echo "$sha" > "$marker"

jq -n --arg files "$(head -20 <<<"$code")" '{decision: "block", reason: ("Code changed since the last commit but no Claude/doc file (CLAUDE.md, README.md, HANDOFF.md, .claude/) did. Follow the update-claude-docs skill: update the related docs now, or state briefly why none need changing. Changed code:\n" + $files)}'

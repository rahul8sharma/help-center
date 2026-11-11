#!/usr/bin/env bash
# PostToolUse(Write|Edit): run rubocop on the Ruby file just edited and feed any offenses back to Claude.
f=$(jq -r '.tool_input.file_path // .tool_response.filePath // empty')
root="${CLAUDE_PROJECT_DIR:-$(pwd)}"
case "$f" in "$root"/*) ;; *) exit 0 ;; esac
case "$f" in *.rb|*.rake|*.ru|*/Gemfile) ;; *) exit 0 ;; esac
[ -f "$f" ] || exit 0
cd "$root" || exit 0
out=$(bin/rubocop --force-exclusion --format simple "$f" 2>&1) && exit 0
jq -n --arg out "$out" '{hookSpecificOutput: {hookEventName: "PostToolUse", additionalContext: ("rubocop offenses in the file just edited (fix them, `bin/rubocop -a <file>` autocorrects most):\n" + $out)}}'

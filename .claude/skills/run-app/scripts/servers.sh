#!/usr/bin/env bash
# Starts/stops the help center on :3100 in the background with a pid file, so nothing
# else (your own bin/dev, the portal on :5000) is touched. Leaves an already-running
# server alone.
# Usage: .claude/skills/run-app/scripts/servers.sh start|stop|status
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
APP_PID=tmp/pids/app-3100.pid
mkdir -p tmp/pids log

code() { curl -s -o /dev/null -w "%{http_code}" "$1" || true; }
status() { echo "app :3100 -> $(code http://localhost:3100/up)"; }

case "${1:-status}" in
  start)
    bin/rails tailwindcss:build >/dev/null 2>&1
    if [[ "$(code http://localhost:3100/up)" != "200" ]]; then
      nohup bin/rails server -p 3100 -P "$APP_PID" > log/app-3100.out 2>&1 &
      for _ in $(seq 1 60); do
        [[ "$(code http://localhost:3100/up)" == "200" ]] && break
        sleep 0.5
      done
    fi
    status
    ;;
  stop)
    if [[ -f "$APP_PID" ]]; then
      kill "$(cat "$APP_PID")" 2>/dev/null || true
      rm -f "$APP_PID"
      sleep 1
    fi
    status
    ;;
  status) status ;;
  *) echo "usage: $0 start|stop|status" >&2; exit 1 ;;
esac

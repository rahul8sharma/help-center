#!/usr/bin/env bash
# Starts/stops the help center (:3100) and the cross-origin widget demo host (:3101)
# in the background, with pid files, so nothing else (e.g. the portal on :5000) is touched.
# Usage: .claude/skills/run-app/scripts/servers.sh start|stop|status
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
APP_PID=tmp/pids/app-3100.pid
DEMO_PID=tmp/pids/demo-3101.pid
mkdir -p tmp/pids log

code() { curl -s -o /dev/null -w "%{http_code}" "$1" || true; }

status() {
  echo "app  :3100 -> $(code http://localhost:3100/up)"
  echo "demo :3101 -> $(code http://localhost:3101/)"
}

stop_pid() {
  if [[ -f "$1" ]]; then
    kill "$(cat "$1")" 2>/dev/null || true
    rm -f "$1"
  fi
}

case "${1:-status}" in
  start)
    bin/rails dartsass:build >/dev/null 2>&1
    if [[ "$(code http://localhost:3100/up)" != "200" ]]; then
      nohup bin/rails server -p 3100 -P "$APP_PID" > log/app-3100.out 2>&1 &
    fi
    if [[ "$(code http://localhost:3101/)" != "200" ]]; then
      nohup bundle exec puma -p 3101 script/widget_demo/config.ru > log/demo-3101.out 2>&1 &
      echo $! > "$DEMO_PID"
    fi
    for _ in $(seq 1 60); do
      [[ "$(code http://localhost:3100/up)" == "200" && "$(code http://localhost:3101/)" == "200" ]] && break
      sleep 0.5
    done
    status
    ;;
  stop)
    stop_pid "$APP_PID"
    stop_pid "$DEMO_PID"
    sleep 1
    status
    ;;
  status) status ;;
  *) echo "usage: $0 start|stop|status" >&2; exit 1 ;;
esac

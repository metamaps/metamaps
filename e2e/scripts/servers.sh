#!/bin/bash
# Start or stop the e2e stack: Rails (puma), the Node realtime server and a delayed_job worker.
# Usage: servers.sh start|stop. Logs go to e2e/.tmp/*.log.
set -euo pipefail
source "$(dirname "$0")/env.sh"
cd "$APP_DIR"

PIDS="$E2E_TMP/pids"

stop() {
  if [ -f "$PIDS" ]; then
    # babel-node runs the server in a child process, so stop children too
    while read -r pid; do
      pkill -TERM -P "$pid" 2>/dev/null || true
      kill "$pid" 2>/dev/null || true
    done < "$PIDS"
    rm -f "$PIDS"
  fi
  # anything still holding our ports is a leftover from an earlier run
  for port in "$E2E_PORT" "$NODE_REALTIME_PORT"; do
    lsof -tiTCP:"$port" -sTCP:LISTEN 2>/dev/null | xargs kill 2>/dev/null || true
  done
}

wait_for_port() {
  for _ in $(seq 1 120); do
    nc -z 127.0.0.1 "$1" 2>/dev/null && return 0
    sleep 1
  done
  echo "timed out waiting for port $1" >&2
  return 1
}

start() {
  stop
  bundle exec rails server -p "$E2E_PORT" -b 127.0.0.1 -P "$E2E_TMP/puma.pid" > "$E2E_TMP/rails.log" 2>&1 &
  echo $! >> "$PIDS"

  # the realtime server runs on the app's node version (.nvmrc), like production:
  # REALTIME_NODE_DIR (set in CI) or nvm, otherwise whatever node is on PATH
  (
    if [ -n "${REALTIME_NODE_DIR:-}" ]; then
      export PATH="$REALTIME_NODE_DIR:$PATH"
    elif [ -s "${NVM_DIR:-}/nvm.sh" ]; then
      # shellcheck disable=SC1091
      source "$NVM_DIR/nvm.sh" && nvm use --silent "$(cat .nvmrc)"
    fi
    exec ./node_modules/.bin/babel-node realtime/realtime-server.js
  ) > "$E2E_TMP/realtime.log" 2>&1 &
  echo $! >> "$PIDS"

  # poll for jobs every second (default 5) so notifications show up quickly in tests
  SLEEP_DELAY=1 bundle exec rake jobs:work > "$E2E_TMP/worker.log" 2>&1 &
  echo $! >> "$PIDS"

  wait_for_port "$NODE_REALTIME_PORT"
  wait_for_port "$E2E_PORT"
  # first request compiles assets, which takes a while; do it before the tests start timing
  curl -s -o /dev/null --max-time 300 "http://127.0.0.1:$E2E_PORT/login"
  echo "==> e2e stack up: http://127.0.0.1:$E2E_PORT (realtime $REALTIME_SERVER)"
}

"${1:?usage: servers.sh start|stop}"

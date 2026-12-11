#!/bin/bash
# Build the e2e database, start the stack, run the Playwright tests, stop the stack.
# Extra arguments go to `playwright test`, e.g. ./run.sh tests/06-realtime-editing.spec.js
# Then watch the videos with: npx playwright show-report
set -uo pipefail
cd "$(dirname "$0")"
source scripts/env.sh

scripts/servers.sh stop   # a leftover e2e stack would hold the database open
scripts/prepare-db.sh || exit 1
scripts/servers.sh start || { scripts/servers.sh stop; exit 1; }
trap 'scripts/servers.sh stop' EXIT

# playwright needs node >= 18; use nvm to get one if it's there, otherwise use what's on PATH
if [ -s "${NVM_DIR:-}/nvm.sh" ]; then
  # shellcheck disable=SC1091
  source "$NVM_DIR/nvm.sh" && nvm use --silent 18 > /dev/null 2>&1 || true
fi
npx playwright test "$@"

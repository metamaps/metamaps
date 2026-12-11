#!/bin/bash
# Put the e2e database back to the seeded state. Runs before every test.
# Truncates and reloads in place, so the running Rails server keeps its connections.
set -euo pipefail
source "$(dirname "$0")/env.sh"
{ cat "$E2E_TMP/truncate.sql"; cat "$E2E_TMP/seed.sql"; } | psql -q -v ON_ERROR_STOP=1 "$E2E_DB" > /dev/null

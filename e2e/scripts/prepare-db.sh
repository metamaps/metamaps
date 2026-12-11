#!/bin/bash
# Build the e2e database from scratch (schema, db/seeds.rb, e2e/seed.rb) and
# snapshot its data to .tmp/seed.sql so each test can be reset quickly.
set -euo pipefail
source "$(dirname "$0")/env.sh"
cd "$APP_DIR"

echo "==> recreating $E2E_DB"
dropdb --if-exists --force "$E2E_DB"
bundle exec rake db:create db:schema:load db:seed > "$E2E_TMP/prepare-db.log" 2>&1
bundle exec rails runner "$E2E_DIR/seed.rb" >> "$E2E_TMP/prepare-db.log" 2>&1
# run the jobs the seed queued (notifications, follows) so the snapshot is settled
bundle exec rake jobs:workoff >> "$E2E_TMP/prepare-db.log" 2>&1
grep -E "^(users|  /maps)" "$E2E_TMP/prepare-db.log" || true

echo "==> snapshotting seed data"
pg_dump --data-only --disable-triggers --no-owner \
  --exclude-table=schema_migrations --exclude-table=ar_internal_metadata \
  "$E2E_DB" > "$E2E_TMP/seed.sql"

# everything the reset needs to truncate, as one statement
psql -Atq "$E2E_DB" -c "
  SELECT 'TRUNCATE ' || string_agg(format('%I', tablename), ', ') || ' RESTART IDENTITY CASCADE;'
  FROM pg_tables WHERE schemaname = 'public'
    AND tablename NOT IN ('schema_migrations', 'ar_internal_metadata')" > "$E2E_TMP/truncate.sql"

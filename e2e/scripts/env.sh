# Environment for the e2e stack: its own database and ports, so it never touches
# your normal development database or the servers on 3000/5001.
# Sourced by the other scripts; expects rbenv, nvm and a local Postgres.

E2E_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_DIR="$(cd "$E2E_DIR/.." && pwd)"
export E2E_DIR APP_DIR

eval "$(rbenv init - bash)"
export PATH="$(brew --prefix postgresql@16 2>/dev/null || echo /usr/lib/postgresql/16)/bin:$PATH"
export FREEDESKTOP_MIME_TYPES_PATH="${FREEDESKTOP_MIME_TYPES_PATH:-/usr/local/share/mime/packages/freedesktop.org.xml}"

# start from the app's .env, then override what the e2e stack needs
set -a
# shellcheck disable=SC1091
[ -f "$APP_DIR/.env" ] && source "$APP_DIR/.env"
set +a

export RAILS_ENV=development
export DB_NAME=metamaps_e2e
export E2E_DB="${DB_NAME}_development"
export E2E_PORT="${E2E_PORT:-3100}"
export NODE_REALTIME_PORT="${E2E_REALTIME_PORT:-5101}"
export REALTIME_SERVER="http://127.0.0.1:${NODE_REALTIME_PORT}"
export MAILER_DEFAULT_URL="127.0.0.1:${E2E_PORT}"
# separate sprockets cache from the dev server, since Metamaps.ServerData.js.erb bakes in REALTIME_SERVER
export ASSETS_VERSION="2.0-e2e"
export PGHOST="${DB_HOST:-localhost}" PGPORT="${DB_PORT:-5432}" PGUSER="$DB_USERNAME" PGPASSWORD="$DB_PASSWORD"

export E2E_TMP="$E2E_DIR/.tmp"
mkdir -p "$E2E_TMP"

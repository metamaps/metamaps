# Environment for the e2e stack: its own database and ports, so it never touches
# your normal development database or the servers on 3000/5001.
# Sourced by the other scripts. Works with rbenv/nvm/Homebrew on a Mac, or with whatever
# ruby, node and Postgres client are on PATH (as in CI).

E2E_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_DIR="$(cd "$E2E_DIR/.." && pwd)"
export E2E_DIR APP_DIR

if command -v rbenv > /dev/null; then eval "$(rbenv init - bash)"; fi
if command -v brew > /dev/null && [ -d "$(brew --prefix postgresql@16)" ]; then
  export PATH="$(brew --prefix postgresql@16)/bin:$PATH"
fi
# Homebrew's shared-mime-info isn't where mimemagic looks by default
BREW_MIME=/usr/local/share/mime/packages/freedesktop.org.xml
if [ -z "${FREEDESKTOP_MIME_TYPES_PATH:-}" ] && [ -f "$BREW_MIME" ]; then
  export FREEDESKTOP_MIME_TYPES_PATH="$BREW_MIME"
fi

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

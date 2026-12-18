#!/usr/bin/env bash
# Run ON THE SERVER, from deploy/: creates .env.production with fresh random
# secrets. Refuses to overwrite an existing file (rotating secrets logs
# everyone out and breaks links already sent by email).
#   ./scripts/gen-env.sh https://shop.example.vn
set -euo pipefail
cd "$(dirname "$0")/.."

HOME_URL="${1:-}"
if [[ -z "$HOME_URL" ]]; then
  echo "Usage: $0 https://your-domain" >&2
  exit 1
fi
if [[ -e .env.production ]]; then
  echo ".env.production already exists; not overwriting." >&2
  exit 1
fi

secret() { openssl rand -hex 32; }

umask 077
cat > .env.production <<EOF
# Generated $(date -u +%Y-%m-%dT%H:%M:%SZ). Keep this file private.
EVERSHOP_HOME_URL=${HOME_URL}
PORT=3000
TRUST_PROXY_HOPS=1

DB_NAME=evershop
DB_USER=evershop
DB_PASSWORD=$(openssl rand -hex 24)
DB_SSLMODE=disable

COOKIE_SECRET=$(secret)
JWT_ADMIN_SECRET=$(secret)
JWT_ADMIN_REFRESH_SECRET=$(secret)
JWT_CUSTOMER_SECRET=$(secret)
JWT_CUSTOMER_REFRESH_SECRET=$(secret)
ORDER_TRACKING_TOKEN_SECRET=$(secret)
CART_RECOVERY_TOKEN_SECRET=$(secret)

SUPPRESS_NO_CONFIG_WARNING=true
EOF
echo "Wrote deploy/.env.production"

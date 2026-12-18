#!/usr/bin/env bash
# Refreshes database/evershop.dump and database/media.tar.gz from a local
# Postgres container, WITHOUT personal or login data, so it is safe to commit
# to a public repository. Works on a temporary copy; the source DB is untouched.
#   ./database/export-demo.sh [db-container]     (default: evershop-db)
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CONTAINER="${1:-evershop-db}"
SRC="${DB_NAME:-evershop}"
TMP=evershop_export
cd "$ROOT"

psql_() { docker exec -i "$CONTAINER" psql -U postgres -v ON_ERROR_STOP=1 -q "$@"; }

psql_ -c "DROP DATABASE IF EXISTS $TMP" -c "CREATE DATABASE $TMP"
trap 'psql_ -c "DROP DATABASE IF EXISTS $TMP" >/dev/null 2>&1 || true' EXIT
docker exec "$CONTAINER" sh -c "pg_dump -U postgres -Fc $SRC | pg_restore -U postgres -d $TMP --no-owner"

psql_ -d "$TMP" <<'SQL'
BEGIN;
-- Test checkouts: orders, carts, payments
TRUNCATE payment_transaction, order_activity, shipment_item, shipment, order_item,
         order_address, "order", cart_item, cart_address, cart CASCADE;
-- Accounts and logins
TRUNCATE session, reset_password_token, admin_user, customer_address, customer,
         contact_submission, event CASCADE;
-- Store contact details become placeholders
UPDATE setting SET value = 'store@example.com' WHERE name = 'storeEmail';
UPDATE setting SET value = '0900000000' WHERE name = 'storePhoneNumber';
UPDATE setting SET value = '' WHERE name = 'storeAddress';
-- Payment credentials, in case any were entered
UPDATE setting SET value = '' WHERE name IN ('stripePublishableKey', 'stripeSecretKey',
  'stripeEndpointSecret', 'paypalClientId', 'paypalClientSecret');
COMMIT;
SQL

docker exec "$CONTAINER" pg_dump -U postgres -Fc --no-owner --no-acl "$TMP" > database/evershop.dump
tar -czf database/media.tar.gz media
ls -lh database/evershop.dump database/media.tar.gz

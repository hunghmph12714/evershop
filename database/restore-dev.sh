#!/usr/bin/env bash
# Loads database/evershop.dump into the Postgres named in the project's .env
# (created by `npm run setup`) and unpacks database/media.tar.gz into media/.
# Replaces that database's contents. Needs Docker (pg_restore runs from the
# postgres:16 image, so no local Postgres client is required).
#   ./database/restore-dev.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if [[ ! -f .env ]]; then
  echo ".env not found: run the installer first (see BUILD.md)." >&2
  exit 1
fi
set -a; source .env; set +a

read -r -p "This replaces database '${DB_NAME}' on ${DB_HOST}:${DB_PORT}. Continue? [y/N] " ok
[[ "$ok" == "y" || "$ok" == "Y" ]] || exit 1

docker run --rm -i --network host -e PGPASSWORD="$DB_PASSWORD" postgres:16 \
  pg_restore -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" -d "$DB_NAME" \
  --clean --if-exists --no-owner --no-acl < database/evershop.dump

tar -xzf database/media.tar.gz -C "$ROOT"
echo "Restored. Create an admin with: node packages/evershop/dist/bin/evershop.js user:create"

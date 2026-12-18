#!/usr/bin/env bash
# Run ON THE SERVER, from deploy/: loads transfer/evershop.dump into the
# production database and unpacks transfer/media.tar.gz into data/media.
# Replaces whatever the database holds, so it is meant for the first deploy.
set -euo pipefail
cd "$(dirname "$0")/.."
set -a; source .env.production; set +a
COMPOSE="docker compose ${COMPOSE_PROJECT:+-p $COMPOSE_PROJECT} -f docker-compose.prod.yml --env-file .env.production"

if [[ ! -f transfer/evershop.dump ]]; then
  echo "transfer/evershop.dump not found" >&2
  exit 1
fi

read -r -p "This replaces the '${DB_NAME}' database on this server. Continue? [y/N] " ok
[[ "$ok" == "y" || "$ok" == "Y" ]] || exit 1

# Stop the app so nothing writes while the restore runs.
$COMPOSE stop app || true
$COMPOSE up -d database
until $COMPOSE exec -T database pg_isready -U "$DB_USER" -d "$DB_NAME" >/dev/null 2>&1; do sleep 2; done

$COMPOSE exec -T database pg_restore -U "$DB_USER" -d "$DB_NAME" \
  --clean --if-exists --no-owner --no-acl /transfer/evershop.dump

if [[ -f transfer/media.tar.gz ]]; then
  mkdir -p data
  tar -xzf transfer/media.tar.gz -C data
fi

$COMPOSE up -d app
echo "Restore done."

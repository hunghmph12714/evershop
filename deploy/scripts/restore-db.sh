#!/usr/bin/env bash
# Run ON THE SERVER, from deploy/: loads a database dump into the production
# database and unpacks the media archive into data/media.
# Replaces whatever the database holds, so it is meant for the first deploy.
#
#   ./scripts/restore-db.sh                 transfer/ (your own export), else
#                                           ../database/ (demo data in the repo)
#   ./scripts/restore-db.sh DUMP [MEDIA]    explicit files
set -euo pipefail
cd "$(dirname "$0")/.."
set -a; source .env.production; set +a
COMPOSE="docker compose ${COMPOSE_PROJECT:+-p $COMPOSE_PROJECT} -f docker-compose.prod.yml --env-file .env.production"

if [[ $# -ge 1 ]]; then
  DUMP="$1"; MEDIA="${2:-}"
elif [[ -f transfer/evershop.dump ]]; then
  DUMP=transfer/evershop.dump; MEDIA=transfer/media.tar.gz
else
  DUMP=../database/evershop.dump; MEDIA=../database/media.tar.gz
fi
if [[ ! -f "$DUMP" ]]; then
  echo "$DUMP not found" >&2
  exit 1
fi
echo "Dump:  $DUMP"
echo "Media: ${MEDIA:-none}"

read -r -p "This replaces the '${DB_NAME}' database on this server. Continue? [y/N] " ok
[[ "$ok" == "y" || "$ok" == "Y" ]] || exit 1

# Stop the app so nothing writes while the restore runs.
$COMPOSE stop app || true
$COMPOSE up -d database
until $COMPOSE exec -T database pg_isready -U "$DB_USER" -d "$DB_NAME" >/dev/null 2>&1; do sleep 2; done

# Custom-format dumps restore fine from stdin, so the file needs no mount.
$COMPOSE exec -T database pg_restore -U "$DB_USER" -d "$DB_NAME" \
  --clean --if-exists --no-owner --no-acl < "$DUMP"

if [[ -n "$MEDIA" && -f "$MEDIA" ]]; then
  mkdir -p data
  tar -xzf "$MEDIA" -C data
fi

$COMPOSE up -d app
echo "Restore done."

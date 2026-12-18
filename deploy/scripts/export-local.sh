#!/usr/bin/env bash
# Run ON THE DEV MACHINE: packs the local database and media/ into
# deploy/transfer/ so they can be copied to the server.
#   ./deploy/scripts/export-local.sh [db-container]   (default: evershop-db)
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
CONTAINER="${1:-evershop-db}"
OUT="$ROOT/deploy/transfer"
mkdir -p "$OUT"

docker exec "$CONTAINER" pg_dump -U postgres -Fc --no-owner --no-acl evershop > "$OUT/evershop.dump"
tar -czf "$OUT/media.tar.gz" -C "$ROOT" media

ls -lh "$OUT"
echo "Copy deploy/transfer/ to the server's deploy/transfer/ (rsync or scp)."

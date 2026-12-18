#!/usr/bin/env bash
# Run ON THE SERVER (cron): dumps the database and media into deploy/backups/,
# keeping the last KEEP_DAYS days. Example crontab line (02:30 every night):
#   30 2 * * * /opt/evershop/deploy/scripts/backup.sh >> /var/log/evershop-backup.log 2>&1
set -euo pipefail
cd "$(dirname "$0")/.."
set -a; source .env.production; set +a
KEEP_DAYS="${KEEP_DAYS:-14}"
STAMP="$(date +%Y-%m-%d_%H%M)"
mkdir -p backups

docker compose ${COMPOSE_PROJECT:+-p $COMPOSE_PROJECT} -f docker-compose.prod.yml --env-file .env.production exec -T database \
  pg_dump -U "$DB_USER" -Fc "$DB_NAME" > "backups/db_$STAMP.dump"
tar -czf "backups/media_$STAMP.tar.gz" -C data media

find backups -type f -mtime +"$KEEP_DAYS" -delete
echo "[$STAMP] backup ok"

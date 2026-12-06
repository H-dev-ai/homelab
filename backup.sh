#!/usr/bin/bash
set -euo pipefail
cd $(dirname "$(readlink -f "$0")")

BACKUP_DIR="./backup"
KEEP=7
STAMP=$(date +%Y%m%d-%H%M%S)
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

log()  { echo -e "\033[32m[backup]\033[0m $*"; }
fail() { echo -e "\033[31m[backup][失败]\033[0m $*" >&2; exit 1; }

mkdir -p "$BACKUP_DIR"

log "备份VaultWarden数据库"
sqlite3 data/vaultwarden/db.sqlite3 ".backup '$WORK/db.sqlite3'" || fail "备份失败"

log "打包数据目录"
tar -czf "$WORK/data.tar.gz" \
	--exclude="data/vaultwarden/db.sqlite3*" \
	data/
ARCHIVE="$BACKUP_DIR/homelab-$STAMP.tar.gz"
tar -czf "$ARCHIVE" -C "$WORK" db.sqlite3 data.tar.gz

tar -tzf $ARCHIVE >/dev/null || fail "备份包校验失败"
log "备份完成 $(du -h "$ARCHIVE" | cut -f1)"

ls -t "$BACKUP_DIR"/homelab-*.tar.gz | tail -n +$((KEEP+1)) | xargs -r rm -f
log "轮转完成,当前保留 $(ls -1 "$BACKUP_DIR"/homelab-*.tar.gz | wc -l) 份"

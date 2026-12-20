#!/bin/sh
# Restore a snapshot into a separate database, leaving campus untouched.
set -eu
cd "$(dirname "$0")/../infra"
db() { docker compose exec -T -u postgres db "$@"; }
target="restore_$(date +%s)"
dump="../secrets/$target.dump"
umask 077
db pg_dump -Fc --exclude-table-data=public.app_session --exclude-table-data=public.auth_window campus > "$dump"
db createdb "$target"
db pg_restore --exit-on-error -d "$target" < "$dump"
query=/config/verify.sql
original=$(db psql -XAt -d campus -v ON_ERROR_STOP=1 -f "$query")
restored=$(db psql -XAt -d "$target" -v ON_ERROR_STOP=1 -f "$query")
test "$original" = "$restored"
test "$(db psql -XAt -d "$target" -c 'SELECT (SELECT count(*) FROM app_session)+(SELECT count(*) FROM auth_window)')" = 0
db psql -d "$target" -c 'SELECT course_code, count(receipt_id), capacity FROM section s LEFT JOIN enrollment e ON s.id=e.section_id GROUP BY s.id ORDER BY course_code'
echo "Verified $dump in $target"

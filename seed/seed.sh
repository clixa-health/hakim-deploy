#!/bin/sh
# Fill each empty database once. A database with any table in it already has
# its data and is left alone, so this is safe on every start.
set -eu
export PGHOST=db PGUSER=hakim PGPASSWORD="$DB_PASSWORD"

fill() {
  db=$1 dump=$2
  tables=$(psql -d "$db" -tAc "select count(*) from information_schema.tables where table_schema = 'public'")
  if [ "$tables" != 0 ]; then
    echo "$db: has data, left as it is"
    return
  fi
  echo "$db: filling from $(basename "$dump")"
  # Roles and grants from the source host do not exist here; those lines
  # fail harmlessly, so the result is checked rather than the exit code.
  pg_restore -d "$db" --no-owner --no-acl "$dump" 2>/dev/null || true
  tables=$(psql -d "$db" -tAc "select count(*) from information_schema.tables where table_schema = 'public'")
  [ "$tables" != 0 ] || { echo "$db: restore failed" >&2; exit 1; }
  echo "$db: $tables tables"
}

fill clinical     /seed/clinical.dump
fill clinical_dev /seed/clinical.dump
fill hakim_web     /seed/web.dump
fill hakim_web_dev /seed/web.dump

# The dump carries the demo accounts (@hakim.test, one shared password that is
# written in the docs). Dev keeps them; production must not let anyone sign in
# with them, so they are suspended there. Run on every start, so one that was
# switched back on by mistake goes off again.
psql -d hakim_web -qc "update \"User\" set \"isActive\" = false where email like '%@hakim.test' and \"isActive\""

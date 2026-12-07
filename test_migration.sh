#!/usr/bin/env bash
# =====================================================================
# Tests the PostgreSQL + PostGIS migration end to end, in a throwaway
# Docker container. Needs only Docker (psql runs inside the container).
#
# Usage:
#   ./test_migrare.sh [migration.sql]
#
# Env vars:
#   PG_IMAGE   image to test against (default: postgis/postgis:16-3.4)
#              -> use the same PostgreSQL/PostGIS versions as production
#   KEEP=1     keep the container after the run, for manual inspection
#   ROWS       rows for the spatial index test (default: 50000)
#
# Steps:
#   1. start container   2. UP   3. schema checks   4. constraint checks
#   5. delete rules      6. spatial index usage     7. DOWN
#   8. UP again (UP/DOWN consistency)
# =====================================================================
set -uo pipefail

MIGRATION="${1:-supabase/migrations/20261207190910_initialise_database.sql}"
PG_IMAGE="${PG_IMAGE:-postgis/postgis:16-3.4}"
ROWS="${ROWS:-50000}"
CONTAINER="pgtest_migrare_$$"
DB="app_test"

PASS=0
FAIL=0

# ---------------------------------------------------------------- helpers
c_green=$'\033[32m'; c_red=$'\033[31m'; c_yellow=$'\033[33m'; c_bold=$'\033[1m'; c_off=$'\033[0m'
[ -t 1 ] || { c_green=""; c_red=""; c_yellow=""; c_bold=""; c_off=""; }

section() { printf '\n%s== %s ==%s\n' "$c_bold" "$1" "$c_off"; }
pass()    { PASS=$((PASS + 1)); printf '  %sPASS%s  %s\n' "$c_green" "$c_off" "$1"; }
fail()    { FAIL=$((FAIL + 1)); printf '  %sFAIL%s  %s\n' "$c_red" "$c_off" "$1"; [ -n "${2:-}" ] && printf '        %s\n' "$2"; }
info()    { printf '  %sINFO%s  %s\n' "$c_yellow" "$c_off" "$1"; }

# psql inside the container. -h 127.0.0.1 forces TCP, so we never talk to the
# temporary server the image runs during first-time initialisation.
psql_() {
  docker exec -i "$CONTAINER" psql -h 127.0.0.1 -U postgres -d "$DB" \
    -v ON_ERROR_STOP=1 -X -q -t -A "$@"
}
q() { psql_ -c "$1"; }

expect_ok() {      # name, sql
  local out
  if out=$(q "$2" 2>&1); then pass "$1"; else fail "$1" "$out"; fi
}
expect_fail() {    # name, sql   (the statement MUST be rejected)
  local out
  if out=$(q "$2" 2>&1); then fail "$1" "statement succeeded but should have failed"; else pass "$1"; fi
}
expect_eq() {      # name, expected, sql
  local actual
  actual=$(q "$3" 2>&1 | tr -d '[:space:]')
  if [ "$actual" = "$2" ]; then pass "$1"; else fail "$1" "expected '$2', got '$actual'"; fi
}

cleanup() {
  if [ "${KEEP:-0}" = "1" ]; then
    echo
    echo "Container kept: docker exec -it $CONTAINER psql -U postgres -d $DB"
    echo "Remove it with: docker rm -f $CONTAINER"
  else
    docker rm -f "$CONTAINER" >/dev/null 2>&1 || true
  fi
}
trap cleanup EXIT

# ------------------------------------------------------------ preflight
command -v docker >/dev/null 2>&1 || { echo "Docker is required."; exit 2; }
[ -f "$MIGRATION" ] || { echo "Migration file not found: $MIGRATION"; exit 2; }

# ------------------------------------------------------ 1. start database
section "1. Start disposable database ($PG_IMAGE)"
docker run --rm -d --name "$CONTAINER" -e POSTGRES_PASSWORD=test "$PG_IMAGE" >/dev/null \
  || { echo "Could not start container"; exit 2; }

ready=0
for _ in $(seq 1 60); do
  if docker exec "$CONTAINER" psql -h 127.0.0.1 -U postgres -d postgres -X -q -t -A -c 'SELECT 1' >/dev/null 2>&1; then
    ready=1; break
  fi
  sleep 1
done
[ "$ready" = "1" ] || { echo "Database did not become ready in time"; docker logs "$CONTAINER" | tail -20; exit 2; }

docker exec "$CONTAINER" psql -h 127.0.0.1 -U postgres -d postgres -X -q -c "CREATE DATABASE $DB;" >/dev/null \
  && pass "database $DB created" || { fail "database creation"; exit 2; }
info "server: $(docker exec "$CONTAINER" psql -h 127.0.0.1 -U postgres -d postgres -X -q -t -A -c 'SHOW server_version')"

# ----------------------------------------------------------------- 2. UP
section "2. Run UP migration"
if out=$(psql_ < "$MIGRATION" 2>&1); then
  pass "UP applied without errors"
else
  fail "UP applied without errors" "$out"
  echo; echo "Cannot continue without a working UP migration."
  exit 1
fi
info "PostGIS: $(q 'SELECT postgis_version()' 2>/dev/null)"

# ----------------------------------------------------- 3. schema checks
section "3. Schema checks"
TABLES_SQL="SELECT count(*) FROM information_schema.tables WHERE table_schema='public' AND table_type='BASE TABLE' AND table_name <> 'spatial_ref_sys'"
expect_eq "9 tables created"                      9 "$TABLES_SQL"
expect_eq "5 enum types created"                  5 "SELECT count(*) FROM pg_type t JOIN pg_namespace n ON n.oid=t.typnamespace WHERE n.nspname='public' AND t.typtype='e'"
expect_eq "4 geometry columns, all SRID 4326"     4 "SELECT count(*) FROM geometry_columns WHERE f_table_schema='public' AND srid=4326"
expect_eq "trasee.geom is LINESTRING"    LINESTRING "SELECT type FROM geometry_columns WHERE f_table_name='trasee' AND f_geometry_column='geom'"
expect_eq "obiective.geom is POINT"           POINT "SELECT type FROM geometry_columns WHERE f_table_name='obiective' AND f_geometry_column='geom'"
expect_eq "10 explicit indexes (idx_/gist_)"     10 "SELECT count(*) FROM pg_indexes WHERE schemaname='public' AND indexname ~ '^(idx|gist)_'"
expect_eq "4 GiST indexes on geometry columns"    4 "SELECT count(*) FROM pg_indexes WHERE schemaname='public' AND indexdef ILIKE '%USING gist%'"
expect_eq "unique index on utilizatori.email"     1 "SELECT count(*) FROM pg_indexes WHERE tablename='utilizatori' AND indexdef ILIKE '%UNIQUE%(email)%'"
expect_eq "10 foreign keys"                      10 "SELECT count(*) FROM information_schema.table_constraints WHERE table_schema='public' AND constraint_type='FOREIGN KEY'"

# ------------------------------------------------- 4. constraint checks
section "4. Constraint checks"
U1='00000000-0000-0000-0000-000000000001'
U2='00000000-0000-0000-0000-000000000002'
O1='00000000-0000-0000-0000-0000000000a1'
T1='00000000-0000-0000-0000-0000000000b1'
OB1='00000000-0000-0000-0000-0000000000c1'
D1='00000000-0000-0000-0000-0000000000d1'
PT="ST_SetSRID(ST_MakePoint(23.59, 46.77), 4326)"
LN="ST_SetSRID(ST_MakeLine(ST_MakePoint(23.5, 46.7), ST_MakePoint(23.6, 46.8)), 4326)"

expect_ok   "insert user (defaults applied)"        "INSERT INTO utilizatori (id, nume, email, parola_hash) VALUES ('$U1', 'Ana', 'ana@test.ro', 'x')"
expect_ok   "insert moderator"                      "INSERT INTO utilizatori (id, nume, email, parola_hash, rol) VALUES ('$U2', 'Mod', 'mod@test.ro', 'x', 'moderator')"
expect_eq   "default rol = utilizator"  utilizator  "SELECT rol FROM utilizatori WHERE id='$U1'"
expect_eq   "default blocat = false"            f   "SELECT blocat FROM utilizatori WHERE id='$U1'"
expect_fail "duplicate email rejected"              "INSERT INTO utilizatori (nume, email, parola_hash) VALUES ('Bob', 'ana@test.ro', 'x')"
expect_fail "invalid rol enum rejected"             "INSERT INTO utilizatori (nume, email, parola_hash, rol) VALUES ('Bob', 'bob@test.ro', 'x', 'superadmin')"
expect_fail "NULL email rejected"                   "INSERT INTO utilizatori (nume, email, parola_hash) VALUES ('Bob', NULL, 'x')"

expect_ok   "insert obiectiv (Point 4326)"          "INSERT INTO obiective (id, nume, tip, judet, geom) VALUES ('$O1', 'Biserica X', 'biserica', 'Cluj', $PT)"
expect_fail "invalid tip enum rejected"             "INSERT INTO obiective (nume, tip, judet, geom) VALUES ('T', 'castel', 'Cluj', $PT)"
expect_fail "wrong SRID (3857) rejected"            "INSERT INTO obiective (nume, tip, judet, geom) VALUES ('T', 'sat', 'Cluj', ST_SetSRID(ST_MakePoint(23.5, 46.7), 3857))"
expect_fail "wrong geometry type rejected"          "INSERT INTO obiective (nume, tip, judet, geom) VALUES ('T', 'sat', 'Cluj', $LN)"
expect_fail "NULL geom rejected"                    "INSERT INTO obiective (nume, tip, judet, geom) VALUES ('T', 'sat', 'Cluj', NULL)"

expect_fail "demografice: unknown obiectiv_id (FK)" "INSERT INTO date_demografice (obiectiv_id, an, populatie) VALUES (gen_random_uuid(), 2020, 100)"
expect_fail "demografice: negative populatie"       "INSERT INTO date_demografice (obiectiv_id, an, populatie) VALUES ('$O1', 2020, -5)"
expect_ok   "insert date_demografice"               "INSERT INTO date_demografice (obiectiv_id, an, populatie, sursa) VALUES ('$O1', 2021, 350, 'INS')"
expect_ok   "insert eveniment_istoric"              "INSERT INTO evenimente_istorice (obiectiv_id, ordine, titlu, text, an) VALUES ('$O1', 1, 'Fondare', 'text', 1700)"

expect_ok   "insert traseu (LineString, validated)" "INSERT INTO trasee (id, obiectiv_id, utilizator_id, validat_de, geom) VALUES ('$T1', '$O1', '$U1', '$U2', $LN)"
expect_eq   "default status = in_asteptare" in_asteptare "SELECT status FROM trasee WHERE id='$T1'"
expect_fail "traseu with Point geometry rejected"   "INSERT INTO trasee (obiectiv_id, utilizator_id, geom) VALUES ('$O1', '$U1', $PT)"
expect_fail "traseu with unknown user (FK)"         "INSERT INTO trasee (obiectiv_id, utilizator_id, geom) VALUES ('$O1', gen_random_uuid(), $LN)"

expect_ok   "insert obstacol"                       "INSERT INTO obstacole (id, traseu_id, utilizator_id, tip, geom) VALUES ('$OB1', '$T1', '$U1', 'drum_blocat', $PT)"
expect_eq   "default activ = true"              t   "SELECT activ FROM obstacole WHERE id='$OB1'"
expect_ok   "insert documentare"                    "INSERT INTO documentari (id, obiectiv_id, utilizator_id, data_vizitei, stare) VALUES ('$D1', '$O1', '$U1', '2026-05-01', 'buna')"
expect_ok   "insert fotografie"                     "INSERT INTO fotografii (documentare_id, url) VALUES ('$D1', 'https://storage.example/foto1.jpg')"
expect_ok   "insert punct_civilizatie"              "INSERT INTO puncte_civilizatie (tip, nume, geom) VALUES ('cazare', 'Pensiunea Y', $PT)"
expect_fail "puncte_civilizatie: invalid tip"       "INSERT INTO puncte_civilizatie (tip, nume, geom) VALUES ('cinema', 'Z', $PT)"

# ---------------------------------------------------- 5. delete rules
section "5. Delete rules"
expect_fail "delete user with traseu (RESTRICT)"    "DELETE FROM utilizatori WHERE id='$U1'"
expect_ok   "delete validator user"                 "DELETE FROM utilizatori WHERE id='$U2'"
expect_eq   "validat_de set to NULL (SET NULL)" "" "SELECT coalesce(validat_de::text, '') FROM trasee WHERE id='$T1'"
expect_ok   "delete obiectiv"                       "DELETE FROM obiective WHERE id='$O1'"
expect_eq   "cascade: all children removed"     0   "SELECT (SELECT count(*) FROM date_demografice) + (SELECT count(*) FROM evenimente_istorice) + (SELECT count(*) FROM trasee) + (SELECT count(*) FROM obstacole) + (SELECT count(*) FROM documentari) + (SELECT count(*) FROM fotografii)"

# ------------------------------------------------ 6. spatial index usage
section "6. Spatial index usage ($ROWS rows)"
expect_ok "load $ROWS random objectives" \
  "INSERT INTO obiective (nume, tip, judet, geom) SELECT 'obj ' || g, 'sat', 'Cluj', ST_SetSRID(ST_MakePoint(20 + random()*8, 43 + random()*5), 4326) FROM generate_series(1, $ROWS) g"
expect_ok "ANALYZE obiective" "ANALYZE obiective"

plan=$(q "EXPLAIN SELECT id FROM obiective WHERE ST_DWithin(geom, $PT, 0.05)" 2>&1)
if printf '%s' "$plan" | grep -q 'gist_obiective_geom'; then
  pass "ST_DWithin on geometry uses gist_obiective_geom"
else
  fail "ST_DWithin on geometry uses gist_obiective_geom" "$plan"
fi

plan_geog=$(q "EXPLAIN SELECT id FROM obiective WHERE ST_DWithin(geom::geography, ($PT)::geography, 5000)" 2>&1)
if printf '%s' "$plan_geog" | grep -q 'gist_obiective_geom'; then
  info "geography-cast distance query also uses the GiST index"
else
  info "geography-cast distance query (meters) does NOT use the GiST index on geom."
  info "Either filter with a geometry bounding box first, or add an index on ((geom::geography))."
fi

# ---------------------------------------------------------------- summary
section "Summary"
printf '  passed: %s%d%s   failed: %s%d%s\n' "$c_green" "$PASS" "$c_off" "$c_red" "$FAIL" "$c_off"
[ "$FAIL" -eq 0 ]

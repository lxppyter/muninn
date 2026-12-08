# 30.3 JIT Configuration: the jit parameters and who can change them,
# enabling JIT only for a reporting role, jit_provider pointing to a
# library that does not exist (JIT silently unavailable), a session-start
# developer option that cannot be changed inside a session, and
# jit_dump_bitcode writing LLVM bitcode files into the data directory.

# @example kur
initdb -D /srv/kargo/veri > /dev/null 2>&1
echo "max_parallel_workers_per_gather = 0" >> /srv/kargo/veri/postgresql.conf
pg_ctl -D /srv/kargo/veri -l /srv/kargo/veri.log start > /dev/null
psql -q -c "CREATE DATABASE kargo"
psql -d kargo -q -c "CREATE TABLE gonderiler (id int, sube int, kg numeric)" -c "INSERT INTO gonderiler SELECT g, g % 80, (g % 500) / 10.0 FROM generate_series(1, 500000) g" -c "VACUUM ANALYZE gonderiler"
psql -c "SELECT name, setting, context FROM pg_settings WHERE name LIKE 'jit%' ORDER BY 1"

# @example rol
psql -q -c "CREATE ROLE analiz LOGIN" -c "GRANT pg_read_all_data TO analiz" -c "ALTER ROLE analiz SET jit = on"
psql -d kargo -Atc "SELECT 'postgres: ' || current_setting('jit') || ', ' || pg_jit_available()"
psql -d kargo -U analiz -Atc "SELECT 'analiz:   ' || current_setting('jit') || ', ' || pg_jit_available()"
psql -c "SELECT r.rolname, s.setconfig FROM pg_db_role_setting s JOIN pg_roles r ON r.oid = s.setrole"

# @example saglayici
echo "jit_provider = 'olmayan_jit'" >> /srv/kargo/veri/postgresql.conf
pg_ctl -D /srv/kargo/veri restart -l /srv/kargo/veri.log > /dev/null
psql -d kargo -q -c "SET jit = on" -c "SHOW jit_provider" -c "SELECT pg_jit_available()"
echo "JIT bölümü: $(psql -d kargo -Atc "SET jit = on" -c "SET jit_above_cost = 0" -c "EXPLAIN SELECT sube, sum(kg) FROM gonderiler GROUP BY sube" | grep -c 'JIT:')"
sed -i '/olmayan_jit/d' /srv/kargo/veri/postgresql.conf
pg_ctl -D /srv/kargo/veri restart -l /srv/kargo/veri.log > /dev/null
echo "geri alındıktan sonra: $(psql -d kargo -qAtc "SET jit = on" -c "SELECT pg_jit_available()")"

# @example oturum error
psql -d kargo -c "SET jit_debugging_support = on"
exit 1

# @example bitcode
ls /srv/kargo/veri | grep -c '\.bc$'
psql -d kargo -q -c "SET jit = on" -c "SET jit_above_cost = 0" -c "SET jit_dump_bitcode = on" -c "SELECT sube, sum(kg) FROM gonderiler GROUP BY sube" > /dev/null
ls /srv/kargo/veri | grep '\.bc$' | sed -E 's/^[0-9]+\.[0-9]+/PID.N/' | sort

# 21.5 Predefined Roles: pg_read_all_data and row level security, pg_monitor,
# pg_signal_backend and its superuser limit, pg_maintain.

# @example kur
initdb -D /srv/servis/data > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/servis/data/postgresql.conf
pg_ctl -D /srv/servis/data -l /srv/servis/sunucu.log start > /dev/null
psql -q <<'SQL'
CREATE SCHEMA atolye;
CREATE TABLE atolye.is_emirleri (id int PRIMARY KEY, plaka text, sube text, tutar numeric);
INSERT INTO atolye.is_emirleri VALUES
  (1, '34 ABC 12', 'kadikoy', 4500), (2, '06 DEF 34', 'cankaya', 1200), (3, '34 GHI 56', 'kadikoy', 800);
CREATE USER rapor;
CREATE USER izleme;
CREATE USER sef;
CREATE USER bakimci;
CREATE USER usta;
GRANT SELECT ON atolye.is_emirleri TO usta;
GRANT USAGE ON SCHEMA atolye TO usta;
SQL
psql -Atc "SELECT string_agg(rolname, ', ' ORDER BY rolname) FROM pg_roles WHERE rolname LIKE 'pg\_%'"

# @example yetkisiz error
psql -U rapor -d postgres -c "SELECT count(*) FROM atolye.is_emirleri"

# @example read-all
psql -q -c "GRANT pg_read_all_data TO rapor"
psql -U rapor -d postgres -c "SELECT sube, sum(tutar) FROM atolye.is_emirleri GROUP BY sube ORDER BY sube"

# @example read-all-yazamaz error
psql -U rapor -d postgres -c "UPDATE atolye.is_emirleri SET tutar = 0"

# @example rls
psql -q <<'SQL'
ALTER TABLE atolye.is_emirleri ENABLE ROW LEVEL SECURITY;
CREATE POLICY sube_kadikoy ON atolye.is_emirleri FOR SELECT TO usta USING (sube = 'kadikoy');
SQL
psql -U usta -d postgres -Atc "SELECT 'usta: ' || count(*) || ' iş emri' FROM atolye.is_emirleri"
psql -U rapor -d postgres -Atc "SELECT 'rapor: ' || count(*) || ' iş emri' FROM atolye.is_emirleri"
psql -q -c "ALTER ROLE rapor BYPASSRLS"
psql -U rapor -d postgres -Atc "SELECT 'rapor, BYPASSRLS ile: ' || count(*) || ' iş emri' FROM atolye.is_emirleri"

# @example monitor
psql -U usta -d postgres -c "SELECT pg_sleep(5)" > /dev/null 2>&1 &
sleep 1
psql -U izleme -d postgres -c "SELECT usename, state, query FROM pg_stat_activity WHERE usename = 'usta'"
psql -q -c "GRANT pg_monitor TO izleme"
psql -U izleme -d postgres -c "SELECT usename, state, query FROM pg_stat_activity WHERE usename = 'usta'"
wait

# @example signal
psql -q -c "GRANT pg_signal_backend TO sef"
psql -U usta -d postgres -c "SELECT pg_sleep(30)" > /dev/null 2> /srv/servis/usta.err &
psql -d postgres -c "SELECT pg_sleep(3)" > /dev/null &
sleep 1
USTA_PID=$(psql -Atc "SELECT pid FROM pg_stat_activity WHERE usename = 'usta' AND query LIKE 'SELECT pg_sleep%'")
ADMIN_PID=$(psql -Atc "SELECT pid FROM pg_stat_activity WHERE usename = 'postgres' AND query = 'SELECT pg_sleep(3)'")
psql -U sef -d postgres -Atc "SELECT 'usta oturumu iptal: ' || pg_cancel_backend($USTA_PID)"
psql -U sef -d postgres -c "SELECT pg_cancel_backend($ADMIN_PID)"
wait
cat /srv/servis/usta.err

# @example maintain-yok
psql -q -c "CREATE TABLE parcalar AS SELECT g AS id, 'parça ' || g AS ad FROM generate_series(1, 1000) g"
psql -U bakimci -d postgres -c "VACUUM parcalar"

# @example maintain
psql -q -c "GRANT pg_maintain TO bakimci"
psql -U bakimci -d postgres -c "VACUUM (ANALYZE) parcalar"
psql -Atc "SELECT 'son vacuum: ' || (last_vacuum IS NOT NULL) || ', son analyze: ' || (last_analyze IS NOT NULL) FROM pg_stat_user_tables WHERE relname = 'parcalar'"

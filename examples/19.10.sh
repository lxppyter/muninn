# 19.10 Vacuuming settings: server-wide defaults and per-table overrides.
# Hastane: a hospital's DBA tunes autovacuum for one huge, busy table.

# @example kur
initdb -D /srv/hastane > /dev/null 2>&1
cat >> /srv/hastane/postgresql.conf <<'CONF'
log_line_prefix = ''
autovacuum = off
CONF
pg_ctl -D /srv/hastane -l /srv/hastane.log -w start > /dev/null
psql -qc "CREATE TABLE tahlil (id int PRIMARY KEY, hasta int, sonuc text)" -c "INSERT INTO tahlil SELECT g, g % 9000, 'normal' FROM generate_series(1, 1000000) g" -c "CREATE TABLE randevu (id int, gun date)" -c "INSERT INTO randevu SELECT g, date '2026-01-01' + g % 30 FROM generate_series(1, 2000) g" -c "VACUUM ANALYZE"
psql -Atc "SELECT relname || ': ' || reltuples::bigint || ' satır' FROM pg_class WHERE relname IN ('tahlil', 'randevu') ORDER BY 1"

# @example baglam
#? Vacuum ayarlarının değerleri ve nerede değiştirilebildikleri. Puan ağırlıkları ve maliyet ayarları dahil.
psql -c "SELECT name, setting, unit, context FROM pg_settings WHERE category LIKE 'Vacuuming%' ORDER BY category, name"

# @example kapali
#? autovacuum_enabled = false yalnızca o tabloyu dışarıda bırakır. Autovacuum'u açıp 3000 satır siliyoruz.
psql -qc "ALTER TABLE randevu SET (autovacuum_enabled = false, autovacuum_vacuum_threshold = 10, autovacuum_vacuum_scale_factor = 0)" -c "ALTER TABLE tahlil SET (autovacuum_vacuum_threshold = 10, autovacuum_vacuum_scale_factor = 0)"
psql -qc "ALTER SYSTEM SET autovacuum = on" -c "ALTER SYSTEM SET autovacuum_naptime = 1" -c "SELECT pg_reload_conf()" > /dev/null
psql -qc "DELETE FROM randevu WHERE id <= 1000" -c "DELETE FROM tahlil WHERE id <= 2000"
for i in $(seq 1 30); do
  n=$(psql -Atc "SELECT autovacuum_count FROM pg_stat_user_tables WHERE relname = 'tahlil'")
  [ "$n" -gt 0 ] && break; sleep 1
done
psql -c "SELECT relname, autovacuum_count FROM pg_stat_user_tables WHERE relname IN ('tahlil', 'randevu') ORDER BY 1"
psql -qc "ALTER SYSTEM RESET autovacuum" -c "ALTER SYSTEM RESET autovacuum_naptime" -c "SELECT pg_reload_conf()" > /dev/null

# @example truncate
#? vacuum_truncate: tablonun sonundaki boş sayfaları geri vermek ACCESS EXCLUSIVE kilit ister. Tabloya özel kapatılabilir.
psql -qc "CREATE TABLE kayit (id int, not_ text)" -c "INSERT INTO kayit SELECT g, repeat('x', 100) FROM generate_series(1, 50000) g" -c "CREATE TABLE kayit2 (LIKE kayit) WITH (vacuum_truncate = false)" -c "INSERT INTO kayit2 SELECT * FROM kayit"
psql -qc "DELETE FROM kayit WHERE id > 10000" -c "DELETE FROM kayit2 WHERE id > 10000" -c "VACUUM kayit" -c "VACUUM kayit2"
psql -c "SELECT relname, pg_relation_size(oid) / 8192 AS sayfa FROM pg_class WHERE relname IN ('kayit', 'kayit2') ORDER BY 1"

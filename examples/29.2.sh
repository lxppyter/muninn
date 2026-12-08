# 29.2 Subscription: a replication role with SELECT and a scram pg_hba line,
# schema copied with pg_dump --schema-only, CREATE SUBSCRIPTION and the initial
# sync (pg_subscription_rel), the logical slot and walsender on the publisher,
# the password visible in subconninfo, a column added only on the publisher
# stopping replication, REFRESH PUBLICATION for a new table, a disabled
# subscription holding WAL, and DROP SUBSCRIPTION removing the slot.

# @example kur
initdb -D /srv/kargo/merkez > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/kargo/merkez/postgresql.conf
sed -i 's/^host\(.*\)trust$/host\1scram-sha-256/' /srv/kargo/merkez/pg_hba.conf
pg_ctl -D /srv/kargo/merkez -l /srv/kargo/merkez.log start > /dev/null
psql -q -c "CREATE DATABASE kargo"
psql -d kargo -q <<'SQL'
CREATE TABLE gonderiler (id int PRIMARY KEY, il text, durum text);
INSERT INTO gonderiler SELECT g, (ARRAY['İzmir','Ankara','Bursa'])[g % 3 + 1], 'yolda' FROM generate_series(1, 1000) g;
CREATE ROLE aktarim LOGIN REPLICATION PASSWORD 'deneme-aktarim';
GRANT SELECT ON gonderiler TO aktarim;
CREATE PUBLICATION rapor_yayini FOR TABLE gonderiler;
SQL
grep -E '^(local|host)' /srv/kargo/merkez/pg_hba.conf

# @example abone
initdb -D /srv/kargo/rapor > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/kargo/rapor/postgresql.conf
pg_ctl -D /srv/kargo/rapor -o "-p 5433" -l /srv/kargo/rapor.log start -w > /dev/null
psql -p 5433 -q -c "CREATE DATABASE rapor"
pg_dump -d kargo --schema-only --no-privileges -t gonderiler | psql -p 5433 -d rapor -q > /dev/null
psql -p 5433 -d rapor -c "CREATE SUBSCRIPTION rapor_abone CONNECTION 'host=127.0.0.1 port=5432 dbname=kargo user=aktarim password=deneme-aktarim' PUBLICATION rapor_yayini"
until [ "$(psql -p 5433 -d rapor -Atc "SELECT bool_and(srsubstate = 'r') FROM pg_subscription_rel")" = "t" ]; do sleep 0.2; done
psql -p 5433 -d rapor -c "SELECT srrelid::regclass AS tablo, srsubstate FROM pg_subscription_rel"
psql -p 5433 -d rapor -c "SELECT count(*) FROM gonderiler"

# @example durum
psql -c "SELECT slot_name, plugin, slot_type, database, active FROM pg_replication_slots"
psql -c "SELECT usename, application_name, state FROM pg_stat_replication"
psql -p 5433 -d rapor -c "SELECT subname, subenabled, subconninfo FROM pg_subscription"

# @example ddl error
psql -d kargo -c "ALTER TABLE gonderiler ADD COLUMN teslim_alan text"
psql -d kargo -c "UPDATE gonderiler SET durum = 'teslim', teslim_alan = 'Ayşe' WHERE id = 1"
until grep -q 'missing replicated column' /srv/kargo/rapor.log; do sleep 0.2; done
grep -m 1 'missing replicated column' /srv/kargo/rapor.log
psql -p 5433 -d rapor -Atc "SELECT 'abonede 1 numara: ' || durum FROM gonderiler WHERE id = 1"
exit 1

# @example ddl-duzelt
psql -p 5433 -d rapor -c "ALTER TABLE gonderiler ADD COLUMN teslim_alan text"
until [ "$(psql -p 5433 -d rapor -Atc "SELECT durum FROM gonderiler WHERE id = 1")" = "teslim" ]; do sleep 0.2; done
psql -p 5433 -d rapor -c "SELECT id, durum, teslim_alan FROM gonderiler WHERE id = 1"

# @example yeni-tablo
psql -d kargo -q -c "CREATE TABLE subeler (id int PRIMARY KEY, ad text)" -c "INSERT INTO subeler VALUES (1, 'Alsancak'), (2, 'Kızılay')" -c "GRANT SELECT ON subeler TO aktarim"
psql -d kargo -c "ALTER PUBLICATION rapor_yayini ADD TABLE subeler"
pg_dump -d kargo --schema-only --no-privileges -t subeler | psql -p 5433 -d rapor -q > /dev/null
sleep 2
psql -p 5433 -d rapor -Atc "SELECT 'REFRESH öncesi: ' || count(*) FROM subeler"
psql -p 5433 -d rapor -c "ALTER SUBSCRIPTION rapor_abone REFRESH PUBLICATION"
until [ "$(psql -p 5433 -d rapor -Atc "SELECT bool_and(srsubstate = 'r') FROM pg_subscription_rel")" = "t" ]; do sleep 0.2; done
psql -p 5433 -d rapor -Atc "SELECT 'REFRESH sonrası: ' || count(*) FROM subeler"

# @example kapali
psql -p 5433 -d rapor -c "ALTER SUBSCRIPTION rapor_abone DISABLE"
until [ "$(psql -Atc "SELECT active FROM pg_replication_slots")" = "f" ]; do sleep 0.2; done
for i in $(seq 1 3); do
  psql -d kargo -q -c "UPDATE gonderiler SET durum = 'dağıtımda'"
  psql -q -c "SELECT pg_switch_wal()" > /dev/null
done
psql -q -c "CHECKPOINT"
psql -c "SELECT slot_name, active, wal_status, pg_wal_lsn_diff(pg_current_wal_lsn(), restart_lsn) > 32 * 1024 * 1024 AS otuz_iki_mb_ustu FROM pg_replication_slots"
psql -p 5433 -d rapor -c "ALTER SUBSCRIPTION rapor_abone ENABLE"
until [ "$(psql -p 5433 -d rapor -Atc "SELECT count(*) FROM gonderiler WHERE durum = 'dağıtımda'")" = "1000" ]; do sleep 0.2; done
psql -p 5433 -d rapor -c "SELECT durum, count(*) FROM gonderiler GROUP BY durum"

# @example sil
psql -p 5433 -d rapor -c "DROP SUBSCRIPTION rapor_abone"
psql -Atc "SELECT 'yayıncıdaki slot sayısı: ' || count(*) FROM pg_replication_slots"
psql -p 5433 -d rapor -Atc "SELECT 'abonedeki satır: ' || count(*) FROM gonderiler"

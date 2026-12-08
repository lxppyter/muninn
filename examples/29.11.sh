# 29.11 Monitoring: pg_stat_subscription on the subscriber, the walsender and
# the logical slot on the publisher, lag in bytes while the subscription is
# disabled, a large transaction spilled to disk (streaming = off) and then
# streamed (streaming = parallel) seen in pg_stat_replication_slots.

# @example kur
initdb -D /srv/lokanta/merkez > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/lokanta/merkez/postgresql.conf
echo "logical_decoding_work_mem = '64kB'" >> /srv/lokanta/merkez/postgresql.conf
pg_ctl -D /srv/lokanta/merkez -l /srv/lokanta/merkez.log start > /dev/null
psql -q -c "CREATE DATABASE lokanta"
psql -d lokanta -q -c "CREATE TABLE siparisler (id int PRIMARY KEY, masa int, tutar numeric)" -c "CREATE PUBLICATION siparis_yayini FOR TABLE siparisler"
initdb -D /srv/lokanta/rapor > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/lokanta/rapor/postgresql.conf
pg_ctl -D /srv/lokanta/rapor -o "-p 5433" -l /srv/lokanta/rapor.log start -w > /dev/null
psql -p 5433 -q -c "CREATE DATABASE rapor"
psql -p 5433 -d rapor -q -c "CREATE TABLE siparisler (id int PRIMARY KEY, masa int, tutar numeric)"
psql -p 5433 -d rapor -q -c "CREATE SUBSCRIPTION siparis_abone CONNECTION 'port=5432 dbname=lokanta' PUBLICATION siparis_yayini WITH (streaming = off)" 2> /dev/null
until [ "$(psql -p 5433 -d rapor -Atc "SELECT bool_and(srsubstate = 'r') FROM pg_subscription_rel")" = "t" ]; do sleep 0.2; done
psql -p 5433 -d rapor -c "SELECT subname, worker_type, pid IS NOT NULL AS calisiyor FROM pg_stat_subscription"
psql -c "SELECT application_name, state FROM pg_stat_replication"

# @example gecikme
psql -p 5433 -d rapor -q -c "ALTER SUBSCRIPTION siparis_abone DISABLE"
until [ "$(psql -Atc "SELECT active FROM pg_replication_slots")" = "f" ]; do sleep 0.2; done
psql -d lokanta -q -c "INSERT INTO siparisler SELECT g, g % 30, 100 FROM generate_series(1, 2000) g"
psql -c "SELECT slot_name, active, pg_wal_lsn_diff(pg_current_wal_lsn(), confirmed_flush_lsn) > 0 AS geride FROM pg_replication_slots"
psql -p 5433 -d rapor -c "SELECT subname, pid IS NOT NULL AS calisiyor FROM pg_stat_subscription"
HEDEF=$(psql -Atc "SELECT pg_current_wal_lsn()")
psql -p 5433 -d rapor -q -c "ALTER SUBSCRIPTION siparis_abone ENABLE"
until [ "$(psql -Atc "SELECT confirmed_flush_lsn >= '$HEDEF' FROM pg_replication_slots")" = "t" ]; do sleep 0.2; done
psql -p 5433 -d rapor -Atc "SELECT 'abonedeki sipariş: ' || count(*) FROM siparisler"

# @example tasma
psql -d lokanta -q -c "INSERT INTO siparisler SELECT g, g % 30, 100 FROM generate_series(2001, 52000) g"
until [ "$(psql -p 5433 -d rapor -Atc "SELECT count(*) FROM siparisler")" = "52000" ]; do sleep 0.2; done
psql -q -c "SELECT pg_stat_force_next_flush()" > /dev/null
until [ "$(psql -Atc "SELECT spill_txns > 0 FROM pg_stat_replication_slots")" = "t" ]; do sleep 0.2; done
psql -c "SELECT slot_name, spill_txns > 0 AS diske_tasti, spill_bytes > 1024 * 1024 AS bir_mb_ustu, stream_txns FROM pg_stat_replication_slots"

# @example akis
psql -p 5433 -d rapor -q -c "ALTER SUBSCRIPTION siparis_abone SET (streaming = parallel)"
until [ "$(psql -Atc "SELECT count(*) FROM pg_stat_replication WHERE state = 'streaming'")" = "1" ]; do sleep 0.2; done
psql -d lokanta -q -c "UPDATE siparisler SET tutar = 120"
until [ "$(psql -p 5433 -d rapor -Atc "SELECT count(*) FROM siparisler WHERE tutar = 120")" = "52000" ]; do sleep 0.2; done
until [ "$(psql -Atc "SELECT stream_txns > 0 FROM pg_stat_replication_slots")" = "t" ]; do sleep 0.2; done
psql -c "SELECT slot_name, stream_txns > 0 AS akisla_gitti, stream_bytes > 1024 * 1024 AS bir_mb_ustu FROM pg_stat_replication_slots"

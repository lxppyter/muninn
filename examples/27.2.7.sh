# 27.2.7 pg_stat_recovery (new in PostgreSQL 19): no row on the primary, one
# row on a streaming standby; last replayed LSN and timeline, the time of the
# last replayed commit, pausing replay (pause_state, receive LSN moving ahead
# of the replayed LSN), resuming, and the view becoming empty after promote.
# LSNs and times differ on every run, so only comparisons are printed.

# @example kur
initdb -D /srv/sifa/birincil > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/sifa/birincil/postgresql.conf
pg_ctl -D /srv/sifa/birincil -l /srv/sifa/birincil.log start > /dev/null
psql -q -c "CREATE DATABASE sifa"
psql -d sifa -q -c "CREATE TABLE randevular (id int PRIMARY KEY, hasta text)"
pg_basebackup -D /srv/sifa/replika -R -c fast
pg_ctl -D /srv/sifa/replika -o "-p 5433" -l /srv/sifa/replika.log start -w > /dev/null
until [ "$(psql -Atc "SELECT state FROM pg_stat_replication")" = "streaming" ]; do sleep 0.2; done
psql -c "SELECT count(*) AS birincilde FROM pg_stat_recovery"
psql -p 5433 -c "SELECT count(*) AS replikada FROM pg_stat_recovery"
psql -p 5433 -c "SELECT promote_triggered, last_replayed_tli, replay_end_lsn = last_replayed_end_lsn AS bosta, pause_state FROM pg_stat_recovery"

# @example uygula
LSN=$(psql -d sifa -Atc "INSERT INTO randevular VALUES (1, 'Ayşe Demir') RETURNING pg_current_wal_insert_lsn()" | head -1)
until [ "$(psql -p 5433 -Atc "SELECT last_replayed_end_lsn >= '$LSN' FROM pg_stat_recovery")" = t ]; do sleep 0.2; done
psql -p 5433 -c "SELECT last_replayed_end_lsn = pg_last_wal_replay_lsn() AS ayni_lsn, recovery_last_xact_time = pg_last_xact_replay_timestamp() AS ayni_zaman, now() - recovery_last_xact_time < interval '1 minute' AS yeni FROM pg_stat_recovery"
psql -p 5433 -d sifa -c "SELECT * FROM randevular"

# @example duraklat
psql -p 5433 -c "SELECT pg_wal_replay_pause()" > /dev/null
until [ "$(psql -p 5433 -Atc "SELECT pause_state FROM pg_stat_recovery")" = paused ]; do sleep 0.2; done
LSN=$(psql -d sifa -Atc "INSERT INTO randevular VALUES (2, 'Can Öztürk') RETURNING pg_current_wal_insert_lsn()" | head -1)
until [ "$(psql -p 5433 -Atc "SELECT pg_last_wal_receive_lsn() >= '$LSN'")" = t ]; do sleep 0.2; done
psql -p 5433 -c "SELECT pause_state, pg_last_wal_receive_lsn() > last_replayed_end_lsn AS alinmis_uygulanmamis FROM pg_stat_recovery"
psql -p 5433 -d sifa -c "SELECT count(*) FROM randevular"

# @example devam
LSN=$(psql -Atc "SELECT pg_current_wal_lsn()")
psql -p 5433 -c "SELECT pg_wal_replay_resume()" > /dev/null
until [ "$(psql -p 5433 -Atc "SELECT last_replayed_end_lsn >= '$LSN' FROM pg_stat_recovery")" = t ]; do sleep 0.2; done
psql -p 5433 -c "SELECT pause_state FROM pg_stat_recovery"
psql -p 5433 -d sifa -c "SELECT count(*) FROM randevular"

# @example promote
psql -p 5433 -c "SELECT pg_promote()"
psql -p 5433 -c "SELECT pg_is_in_recovery(), (SELECT count(*) FROM pg_stat_recovery) AS satir"

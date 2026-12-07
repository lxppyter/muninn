# 26.2.8 Synchronous Replication: synchronous_standby_names and sync_state,
# remote_apply making a commit visible on the standby at once, a COMMIT that
# hangs when the synchronous standby is down (wait event SyncRep), cancelling
# it (already committed locally), and releasing waits by clearing the setting.

# @example kur
initdb -D /srv/cuzdan/birincil > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/cuzdan/birincil/postgresql.conf
pg_ctl -D /srv/cuzdan/birincil -l /srv/cuzdan/birincil.log start > /dev/null
psql -q -c "CREATE DATABASE cuzdan"
psql -d cuzdan -q -c "CREATE TABLE transferler (id int PRIMARY KEY, gonderen text, alan text, tutar int)"
pg_basebackup -D /srv/cuzdan/replika -R -c fast
echo "cluster_name = 'yedek'" >> /srv/cuzdan/replika/postgresql.conf
pg_ctl -D /srv/cuzdan/replika -o "-p 5433" -l /srv/cuzdan/replika.log start -w > /dev/null
psql -q -c "ALTER SYSTEM SET synchronous_standby_names = 'yedek'" -c "SELECT pg_reload_conf()"
until [ "$(psql -Atc "SELECT sync_state FROM pg_stat_replication")" = "sync" ]; do sleep 0.2; done
psql -c "SELECT application_name, state, sync_state FROM pg_stat_replication"

# @example remote-apply
psql -d cuzdan <<'SQL'
SET synchronous_commit = remote_apply;
INSERT INTO transferler VALUES (1, 'Ayşe', 'Mehmet', 200);
SQL
psql -p 5433 -d cuzdan -c "SELECT * FROM transferler"

# @example bekleyen
pg_ctl -D /srv/cuzdan/replika stop > /dev/null
psql -d cuzdan -c "INSERT INTO transferler VALUES (2, 'Mehmet', 'Zeynep', 50)" > /srv/cuzdan/oturum.txt 2>&1 &
sleep 2
psql -c "SELECT state, wait_event_type, wait_event, query FROM pg_stat_activity WHERE wait_event = 'SyncRep'"
psql -q -c "SELECT pg_cancel_backend(pid) FROM pg_stat_activity WHERE wait_event = 'SyncRep'" > /dev/null
wait
cat /srv/cuzdan/oturum.txt
psql -d cuzdan -c "SELECT * FROM transferler ORDER BY id"

# @example birak
psql -d cuzdan -c "INSERT INTO transferler VALUES (3, 'Zeynep', 'Ayşe', 75)" > /srv/cuzdan/oturum2.txt 2>&1 &
sleep 2
psql -Atc "SELECT count(*) AS bekleyen FROM pg_stat_activity WHERE wait_event = 'SyncRep'"
psql -q -c "ALTER SYSTEM RESET synchronous_standby_names" -c "SELECT pg_reload_conf()"
wait
cat /srv/cuzdan/oturum2.txt

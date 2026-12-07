# 26.2.5 Streaming Replication (with the setup steps of 26.2.3-26.2.4):
# a replication role and pg_hba.conf line, pg_basebackup -R creating a
# standby, pg_stat_replication on the primary and pg_stat_wal_receiver on
# the standby, changes flowing, writes refused on the standby, lag in bytes,
# and a standby catching up after being stopped.

# @example kur
initdb -D /srv/kargo/birincil > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/kargo/birincil/postgresql.conf
echo "host replication replikator 127.0.0.1/32 scram-sha-256" >> /srv/kargo/birincil/pg_hba.conf
pg_ctl -D /srv/kargo/birincil -l /srv/kargo/birincil.log start > /dev/null
psql -q <<'SQL'
CREATE ROLE replikator REPLICATION LOGIN PASSWORD 'deneme-repl';
CREATE DATABASE kargo;
SQL
psql -d kargo -q -c "CREATE TABLE gonderiler (takip_no int PRIMARY KEY, durum text)" -c "INSERT INTO gonderiler SELECT g, 'yolda' FROM generate_series(1, 1000) g"
psql -c "SHOW wal_level" -c "SHOW max_wal_senders"

# @example replika
PGPASSWORD=deneme-repl pg_basebackup -h 127.0.0.1 -U replikator -D /srv/kargo/replika -R -c fast
ls /srv/kargo/replika | grep signal
grep -o "user=[a-z]*\|host=[0-9.]*\|port=[0-9]*" /srv/kargo/replika/postgresql.auto.conf
pg_ctl -D /srv/kargo/replika -o "-p 5433" -l /srv/kargo/replika.log start -w > /dev/null
grep -E 'entering standby|consistent recovery|started streaming|read-only' /srv/kargo/replika.log | sed 's/ at 0.*//'

# @example durum
psql -c "SELECT usename, application_name, client_addr, state, sync_state FROM pg_stat_replication"
psql -p 5433 -c "SELECT pg_is_in_recovery(), status, sender_host, sender_port FROM pg_stat_wal_receiver"

# @example akis
psql -d kargo -q -c "UPDATE gonderiler SET durum = 'teslim edildi' WHERE takip_no <= 300"
until [ "$(psql -Atc "SELECT replay_lsn = pg_current_wal_lsn() FROM pg_stat_replication")" = "t" ]; do sleep 0.2; done
psql -p 5433 -d kargo -c "SELECT durum, count(*) FROM gonderiler GROUP BY durum ORDER BY durum"

# @example yazma error
psql -p 5433 -d kargo -c "UPDATE gonderiler SET durum = 'kayıp' WHERE takip_no = 1"

# @example gecikme
pg_ctl -D /srv/kargo/replika stop > /dev/null
psql -d kargo -q -c "INSERT INTO gonderiler SELECT g, 'yolda' FROM generate_series(1001, 6000) g"
psql -c "SELECT count(*) AS bagli_replika FROM pg_stat_replication"
pg_ctl -D /srv/kargo/replika -o "-p 5433" -l /srv/kargo/replika.log start -w > /dev/null
until [ "$(psql -Atc "SELECT replay_lsn = pg_current_wal_lsn() FROM pg_stat_replication")" = "t" ]; do sleep 0.2; done
psql -c "SELECT application_name, pg_wal_lsn_diff(pg_current_wal_lsn(), replay_lsn) AS gecikme_bayt FROM pg_stat_replication"
psql -p 5433 -d kargo -c "SELECT count(*) FROM gonderiler"

# 28.3 Write-Ahead Logging: the pg_wal directory, LSNs moving with each
# change, pg_waldump showing a transfer's WAL records, and crash recovery:
# after an immediate stop the committed transfer is replayed from WAL and
# the uncommitted one is gone.

# @example kur
initdb -D /srv/cuzdan/data > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/cuzdan/data/postgresql.conf
pg_ctl -D /srv/cuzdan/data -l /srv/cuzdan/sunucu.log start > /dev/null
psql -q -c "CREATE DATABASE cuzdan"
psql -d cuzdan -q <<'SQL'
CREATE TABLE hesaplar (ad text PRIMARY KEY, bakiye int);
INSERT INTO hesaplar VALUES ('Ayşe', 1000), ('Mehmet', 500);
SQL
ls /srv/cuzdan/data/pg_wal

# @example lsn
psql -d cuzdan <<'SQL'
SELECT pg_current_wal_lsn() AS once \gset
BEGIN;
UPDATE hesaplar SET bakiye = bakiye - 200 WHERE ad = 'Ayşe';
UPDATE hesaplar SET bakiye = bakiye + 200 WHERE ad = 'Mehmet';
COMMIT;
SELECT :'once' AS once, pg_current_wal_lsn() AS sonra,
       pg_wal_lsn_diff(pg_current_wal_lsn(), :'once') AS bayt;
SQL

# @example waldump
psql -d cuzdan -Atq <<'SQL' > /srv/cuzdan/aralik
SELECT pg_current_wal_lsn();
UPDATE hesaplar SET bakiye = bakiye - 50 WHERE ad = 'Mehmet';
SELECT pg_current_wal_lsn();
SQL
pg_waldump -p /srv/cuzdan/data/pg_wal -s $(sed -n 1p /srv/cuzdan/aralik) -e $(sed -n 2p /srv/cuzdan/aralik) 2>/dev/null \
  | grep -v 'tx: *0,' \
  | sed -E 's/^rmgr: (\S+) .*tx: +([0-9]+), lsn: (\S+),.*desc: (\S+).*/\1  tx=\2  lsn=\3  \4/'

# @example cokme
psql -d cuzdan -c "BEGIN; UPDATE hesaplar SET bakiye = bakiye + 300 WHERE ad = 'Ayşe'; SELECT pg_sleep(30);" > /dev/null 2>&1 &
sleep 1
psql -d cuzdan -c "SELECT state, query FROM pg_stat_activity WHERE datname = 'cuzdan' AND pid <> pg_backend_pid()"
psql -d cuzdan -c "SELECT ad, bakiye FROM hesaplar ORDER BY ad"
pg_ctl -D /srv/cuzdan/data stop -m immediate
wait

# @example kurtarma
pg_ctl -D /srv/cuzdan/data -l /srv/cuzdan/sunucu.log start -w > /dev/null
grep -E 'not properly shut down|redo starts|redo done|ready to accept' /srv/cuzdan/sunucu.log | tail -4 | sed 's/ system usage.*//'
psql -d cuzdan -c "SELECT ad, bakiye FROM hesaplar ORDER BY ad"

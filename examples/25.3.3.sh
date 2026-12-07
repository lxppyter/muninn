# 25.3.3 Making an Incremental Backup: summarize_wal, a full backup, an
# incremental backup that holds only the changed blocks, pg_combinebackup
# rebuilding a full data directory and starting it, an incremental backup
# that cannot be used alone, and summarize_wal turned off.

# @example kur
initdb -D /srv/kuyumcu/data > /dev/null 2>&1
mkdir /srv/yedek
cat >> /srv/kuyumcu/data/postgresql.conf <<'CONF'
log_line_prefix = ''
summarize_wal = on
CONF
pg_ctl -D /srv/kuyumcu/data -l /srv/kuyumcu/sunucu.log start > /dev/null
psql -q -c "CREATE DATABASE kuyumcu"
psql -d kuyumcu -q <<'SQL'
CREATE TABLE urunler (id int PRIMARY KEY, ad text, gram numeric);
INSERT INTO urunler SELECT g, 'bilezik ' || g, 10 + g % 20 FROM generate_series(1, 200000) g;
CREATE TABLE satislar (id int, urun_id int, tarih date);
SQL
psql -c "SHOW summarize_wal"

# @example tam
pg_basebackup -D /srv/yedek/pazartesi -c fast
du -sh --apparent-size /srv/yedek/pazartesi/base /srv/yedek/pazartesi/pg_wal

# @example artimli
psql -d kuyumcu -q -c "INSERT INTO satislar VALUES (1, 42, '2026-12-08'), (2, 7, '2026-12-08')"
pg_basebackup -D /srv/yedek/sali -c fast --incremental=/srv/yedek/pazartesi/backup_manifest
du -sh --apparent-size /srv/yedek/sali/base /srv/yedek/sali/pg_wal
grep 'INCREMENTAL' /srv/yedek/sali/backup_label

# @example birlestir
pg_combinebackup /srv/yedek/pazartesi /srv/yedek/sali -o /srv/yedek/birlesik
pg_verifybackup /srv/yedek/birlesik
pg_ctl -D /srv/yedek/birlesik -o "-p 5433" -l /srv/yedek/birlesik.log start -w > /dev/null
psql -p 5433 -d kuyumcu -c "SELECT (SELECT count(*) FROM urunler) AS urun, (SELECT count(*) FROM satislar) AS satis"
pg_ctl -D /srv/yedek/birlesik stop > /dev/null

# @example tek-basina error
pg_combinebackup /srv/yedek/sali -o /srv/yedek/yalniz

# @example kapali error
psql -q -c "ALTER SYSTEM SET summarize_wal = off" -c "SELECT pg_reload_conf()"
sleep 1
pg_basebackup -D /srv/yedek/carsamba -c fast --incremental=/srv/yedek/sali/backup_manifest

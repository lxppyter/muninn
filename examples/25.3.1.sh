# 25.3.1 Setting Up WAL Archiving: archive_mode and archive_command,
# pg_switch_wal sending a finished segment to the archive, pg_stat_archiver,
# a failing archive_command leaving .ready files and WAL piling up in pg_wal,
# and the archiver catching up once the archive is back.

# @example kur
initdb -D /srv/veteriner/data > /dev/null 2>&1
mkdir /srv/arsiv
cat >> /srv/veteriner/data/postgresql.conf <<'CONF'
log_line_prefix = ''
archive_mode = on
archive_command = 'test ! -f /srv/arsiv/%f && cp %p /srv/arsiv/%f'
CONF
pg_ctl -D /srv/veteriner/data -l /srv/veteriner/sunucu.log start > /dev/null
psql -c "SHOW archive_mode" -c "SHOW archive_command"
psql -q -c "CREATE DATABASE veteriner"
psql -d veteriner -q -c "CREATE TABLE asilar (hayvan text, asi text, tarih date)"

# @example gecis
psql -d veteriner -q -c "INSERT INTO asilar VALUES ('Pamuk', 'kuduz', '2026-12-01')"
psql -Atc "SELECT pg_walfile_name(pg_current_wal_lsn())"
psql -q -c "SELECT pg_switch_wal()" > /dev/null
until [ "$(psql -Atc 'SELECT archived_count FROM pg_stat_archiver')" -ge 1 ]; do sleep 0.2; done
ls /srv/arsiv
psql -c "SELECT archived_count, last_archived_wal, failed_count FROM pg_stat_archiver"

# @example hata
mv /srv/arsiv /srv/arsiv_takili_degil
for i in 1 2 3; do
  psql -d veteriner -q -c "INSERT INTO asilar VALUES ('Karabaş', 'karma', '2026-12-0$i')"
  psql -q -c "SELECT pg_switch_wal()" > /dev/null
done
until [ "$(psql -Atc 'SELECT failed_count FROM pg_stat_archiver')" -ge 1 ]; do sleep 0.2; done
grep -m 2 -A 1 'archive command failed' /srv/veteriner/sunucu.log | head -2
ls /srv/veteriner/data/pg_wal/archive_status
psql -c "SELECT archived_count, last_archived_wal, last_failed_wal FROM pg_stat_archiver"

# @example duzeldi
mv /srv/arsiv_takili_degil /srv/arsiv
psql -d veteriner -q -c "INSERT INTO asilar VALUES ('Tekir', 'kuduz', '2026-12-05')"
psql -q -c "SELECT pg_switch_wal()" > /dev/null
until [ "$(psql -Atc 'SELECT archived_count FROM pg_stat_archiver')" -ge 5 ]; do sleep 0.2; done
ls /srv/arsiv
ls /srv/veteriner/data/pg_wal/archive_status

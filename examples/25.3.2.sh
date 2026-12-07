# 25.3.2 Making a Base Backup: pg_basebackup -X stream, backup_label,
# backup_manifest and pg_verifybackup (and a tampered backup failing it),
# starting a copy from the backup, the tar format, and pg_basebackup
# refusing a source page whose checksum is wrong.

# @example kur
initdb -D /srv/otel/data > /dev/null 2>&1
mkdir /srv/arsiv /srv/yedek
cat >> /srv/otel/data/postgresql.conf <<'CONF'
log_line_prefix = ''
archive_mode = on
archive_command = 'test ! -f /srv/arsiv/%f && cp %p /srv/arsiv/%f'
CONF
pg_ctl -D /srv/otel/data -l /srv/otel/sunucu.log start > /dev/null
psql -q -c "CREATE DATABASE otel"
psql -d otel -q <<'SQL'
CREATE TABLE rezervasyonlar (id int PRIMARY KEY, misafir text, giris date);
INSERT INTO rezervasyonlar SELECT g, 'misafir ' || g, date '2026-12-01' + g % 30 FROM generate_series(1, 5000) g;
SQL
psql -d otel -c "SELECT count(*) FROM rezervasyonlar"

# @example al
pg_basebackup -D /srv/yedek/taban -X stream -c fast
ls /srv/yedek/taban

# @example etiket
grep -v 'TIME' /srv/yedek/taban/backup_label

# @example dogrula
pg_verifybackup /srv/yedek/taban

# @example bozuk-yedek error
cp -r /srv/yedek/taban /srv/yedek/kurcalanmis
dosya=$(psql -d otel -Atc "SELECT pg_relation_filepath('rezervasyonlar')")
printf 'x' >> /srv/yedek/kurcalanmis/$dosya
pg_verifybackup /srv/yedek/kurcalanmis

# @example calistir
pg_ctl -D /srv/yedek/taban -o "-p 5433 -c archive_mode=off" -l /srv/yedek/kopya.log start -w > /dev/null
psql -p 5433 -d otel -c "SELECT count(*) FROM rezervasyonlar"
pg_ctl -D /srv/yedek/taban stop > /dev/null

# @example tar
pg_basebackup -D /srv/yedek/tar -Ft -z -X stream -c fast
ls /srv/yedek/tar
pg_verifybackup -n /srv/yedek/tar

# @example checksum error
dosya=$(psql -d otel -Atc "SELECT pg_relation_filepath('rezervasyonlar')")
psql -q -c "CHECKPOINT"
printf 'x' | dd of=/srv/otel/data/$dosya bs=1 seek=5000 conv=notrunc status=none
pg_basebackup -D /srv/yedek/bozuk -X stream -c fast

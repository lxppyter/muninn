# 28.2 Data Checksums: checksums on by default, a page corrupted on disk,
# the read error and the checksum_failures counter, pg_checksums --check
# (only on a stopped cluster), ignore_checksum_failure returning the wrong
# value, and enabling checksums offline on an old-style cluster.

# @example kur
initdb -D /srv/noter/data > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/noter/data/postgresql.conf
pg_ctl -D /srv/noter/data -l /srv/noter/sunucu.log start > /dev/null
psql -c "SHOW data_checksums"
psql -q -c "CREATE DATABASE noter"
psql -d noter -q <<'SQL'
CREATE TABLE senetler (no int, belge text);
INSERT INTO senetler VALUES
  (1, 'Tapu satış senedi, bedel 1.250.000 TL'),
  (2, 'Kira sözleşmesi, aylık 18.000 TL'),
  (3, 'Vekaletname');
SQL
psql -d noter -c "SELECT * FROM senetler"
psql -d noter -Atc "SELECT pg_relation_filepath('senetler')" | tee /srv/noter/dosya

# @example bozul error
pg_ctl -D /srv/noter/data stop > /dev/null
dosya=/srv/noter/data/$(cat /srv/noter/dosya)
yer=$(grep -boa '1.250.000' "$dosya" | cut -d: -f1)
printf '9' | dd of="$dosya" bs=1 seek="$yer" conv=notrunc status=none
pg_ctl -D /srv/noter/data -l /srv/noter/sunucu.log start > /dev/null
psql -d noter -c "SELECT * FROM senetler"

# @example sayac
psql -c "SELECT datname, checksum_failures FROM pg_stat_database WHERE datname = 'noter'"

# @example calisirken error
pg_checksums --check -D /srv/noter/data

# @example kontrol error
pg_ctl -D /srv/noter/data stop > /dev/null
pg_checksums --check -D /srv/noter/data
status=$?
pg_ctl -D /srv/noter/data -l /srv/noter/sunucu.log start > /dev/null
exit $status

# @example yoksay
psql -d noter <<'SQL'
SET ignore_checksum_failure = on;
SELECT * FROM senetler;
SQL

# @example etkinlestir
pg_ctl -D /srv/noter/data stop > /dev/null
initdb --no-data-checksums -D /srv/eski/data > /dev/null 2>&1
pg_ctl -D /srv/eski/data -l /srv/eski/sunucu.log start > /dev/null
psql -c "SHOW data_checksums"
pg_ctl -D /srv/eski/data stop > /dev/null
pg_checksums --enable -D /srv/eski/data
pg_ctl -D /srv/eski/data -l /srv/eski/sunucu.log start > /dev/null
psql -c "SHOW data_checksums"

# 28.6 WAL Internals: decoding a segment file name, a raw pg_waldump record,
# pg_waldump --stats showing full-page images after a checkpoint,
# pg_controldata's checkpoint and REDO locations, and a cluster that cannot
# start after its pg_wal files were deleted by hand.

# @example kur
initdb -D /srv/kargo/data > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/kargo/data/postgresql.conf
pg_ctl -D /srv/kargo/data -l /srv/kargo/sunucu.log start > /dev/null
psql -q -c "CREATE DATABASE kargo"
psql -d kargo -q <<'SQL'
CREATE TABLE gonderiler (takip_no int PRIMARY KEY, durum text);
INSERT INTO gonderiler SELECT g, 'yolda' FROM generate_series(1, 10000) g;
SQL
psql -c "SHOW wal_segment_size"

# @example dosya-adi
psql -d kargo <<'SQL'
SELECT pg_current_wal_lsn() AS lsn,
       pg_walfile_name(pg_current_wal_lsn()) AS dosya,
       (pg_walfile_name_offset(pg_current_wal_lsn())).file_offset AS dosyadaki_yer;
SQL

# @example ham
psql -d kargo -Atq <<'SQL' > /srv/kargo/aralik
SELECT pg_current_wal_lsn();
INSERT INTO gonderiler VALUES (10001, 'şubede');
SELECT pg_current_wal_lsn();
SQL
pg_waldump -p /srv/kargo/data/pg_wal -s $(sed -n 1p /srv/kargo/aralik) -e $(sed -n 2p /srv/kargo/aralik) 2>/dev/null \
  | grep -v 'tx: *0,' | grep -v 'desc: COMMIT'

# @example istatistik
psql -d kargo -Atq <<'SQL' > /srv/kargo/aralik
CHECKPOINT;
SELECT pg_current_wal_lsn();
UPDATE gonderiler SET durum = 'teslim edildi' WHERE takip_no <= 5000;
SELECT pg_current_wal_lsn();
SQL
pg_waldump --stats=record -p /srv/kargo/data/pg_wal -s $(sed -n 1p /srv/kargo/aralik) -e $(sed -n 2p /srv/kargo/aralik) 2>/dev/null \
  | awk '$2 != "0"'

# @example kontrol
psql -q -c "CHECKPOINT"
pg_controldata /srv/kargo/data | grep -E "cluster state|TimeLineID|Latest checkpoint location|REDO location|REDO WAL file"

# @example silinen error
pg_ctl -D /srv/kargo/data stop > /dev/null
rm /srv/kargo/data/pg_wal/0000*
pg_ctl -D /srv/kargo/data -l /srv/kargo/sunucu.log start -w > /dev/null
status=$?
grep -E "PANIC|could not locate" /srv/kargo/sunucu.log
exit $status

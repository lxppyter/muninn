# 25.3.5 Recovering Using a Continuous Archive Backup (PITR) and 25.3.6
# Timelines: a base backup and a WAL archive, an accidental DROP TABLE,
# finding the dropping transaction in the archived WAL, a restore that
# includes the drop (wrong), a restore that stops just before it and pauses,
# checking and promoting, the new timeline and its history file, and moving
# the recovered table back to the live server.

# @example kur
initdb -D /srv/defter/data > /dev/null 2>&1
mkdir /srv/arsiv /srv/yedek
cat >> /srv/defter/data/postgresql.conf <<'CONF'
log_line_prefix = ''
archive_mode = on
archive_command = 'test ! -f /srv/arsiv/%f && cp %p /srv/arsiv/%f'
CONF
pg_ctl -D /srv/defter/data -l /srv/defter/sunucu.log start > /dev/null
psql -q -c "CREATE DATABASE defter"
psql -d defter -q <<'SQL'
CREATE TABLE faturalar (no int PRIMARY KEY, musteri text, tutar numeric);
CREATE TABLE tahsilatlar (fatura_no int, tutar numeric);
INSERT INTO faturalar SELECT g, 'müşteri ' || g, 1000 + g FROM generate_series(1, 100) g;
SQL
pg_basebackup -D /srv/yedek/gece -c fast
psql -d defter -c "SELECT count(*) AS fatura FROM faturalar"

# @example gun
psql -d defter -q -c "INSERT INTO faturalar SELECT g, 'müşteri ' || g, 1000 + g FROM generate_series(101, 150) g"
psql -d defter -c "SELECT count(*) AS fatura FROM faturalar"
psql -d defter -c "DROP TABLE faturalar"
psql -d defter -q -c "INSERT INTO tahsilatlar VALUES (42, 1042)"
psql -q -c "SELECT pg_switch_wal()" > /dev/null
until [ -z "$(ls /srv/defter/data/pg_wal/archive_status | grep ready)" ]; do sleep 0.2; done
ls /srv/arsiv

# @example bul
for f in /srv/arsiv/0000*; do pg_waldump "$f" 2>/dev/null; done \
  | grep 'desc: COMMIT.*rels:' \
  | sed -E 's/.*tx: +([0-9]+), lsn: ([^,]+),.*/tx=\1  lsn=\2/'

# @example dahil error
xid=$(for f in /srv/arsiv/0000*; do pg_waldump "$f" 2>/dev/null; done | grep 'desc: COMMIT.*rels:' | sed -E 's/.*tx: +([0-9]+),.*/\1/')
cp -r /srv/yedek/gece /srv/geri1
cat >> /srv/geri1/postgresql.conf <<CONF
port = 5433
archive_mode = off
restore_command = 'cp /srv/arsiv/%f %p'
recovery_target_xid = '$xid'
CONF
touch /srv/geri1/recovery.signal
pg_ctl -D /srv/geri1 -l /srv/geri1.log start -w > /dev/null
grep 'recovery stopping' /srv/geri1.log | sed 's/, time .*//'
psql -p 5433 -d defter -c "SELECT count(*) FROM faturalar"
status=$?
pg_ctl -D /srv/geri1 stop -m fast > /dev/null
exit $status

# @example geri-yukle
xid=$(for f in /srv/arsiv/0000*; do pg_waldump "$f" 2>/dev/null; done | grep 'desc: COMMIT.*rels:' | sed -E 's/.*tx: +([0-9]+),.*/\1/')
cp -r /srv/yedek/gece /srv/geri2
cat >> /srv/geri2/postgresql.conf <<CONF
port = 5434
archive_mode = off
restore_command = 'cp /srv/arsiv/%f %p'
recovery_target_xid = '$xid'
recovery_target_inclusive = off
CONF
touch /srv/geri2/recovery.signal
pg_ctl -D /srv/geri2 -l /srv/geri2.log start -w > /dev/null
grep -E 'starting point-in-time|recovery stopping|pausing|pg_wal_replay_resume' /srv/geri2.log | sed 's/, time .*//'
psql -p 5434 -d defter -c "SELECT pg_is_in_recovery(), (SELECT count(*) FROM tahsilatlar) AS tahsilat"

# @example kilit error
psql -p 5434 -d defter -c "SELECT locktype, mode, granted FROM pg_locks WHERE relation = 'faturalar'::regclass"
psql -p 5434 -d defter -c "SET lock_timeout = '2s'" -c "SELECT count(*) FROM faturalar"

# @example promote
psql -p 5434 -q -c "SELECT pg_wal_replay_resume()" > /dev/null
until [ "$(psql -p 5434 -Atc 'SELECT pg_is_in_recovery()')" = "f" ]; do sleep 0.2; done
grep -E 'selected new timeline|archive recovery complete|ready to accept connections' /srv/geri2.log
psql -p 5434 -d defter -c "SELECT pg_is_in_recovery(), (SELECT count(*) FROM faturalar) AS fatura, (SELECT count(*) FROM tahsilatlar) AS tahsilat"

# @example timeline
ls /srv/geri2/pg_wal | grep -v -E 'archive_status|summaries'
cat /srv/geri2/pg_wal/00000002.history
pg_controldata /srv/geri2 | grep "Latest checkpoint's TimeLineID"

# @example tasi
pg_dump -p 5434 -d defter -t faturalar | psql -q -d defter > /dev/null
psql -d defter -c "SELECT (SELECT count(*) FROM faturalar) AS fatura, (SELECT count(*) FROM tahsilatlar) AS tahsilat"

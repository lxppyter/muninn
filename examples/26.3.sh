# 26.3 Failover: the primary crashes, the standby is promoted with pg_promote()
# and moves to timeline 2, the old primary comes back and accepts writes too
# (split brain), it cannot simply follow the new primary, and pg_rewind turns it
# into a standby of the new primary.

# @example kur
initdb -D /srv/vet/a > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/vet/a/postgresql.conf
echo "wal_keep_size = '128MB'" >> /srv/vet/a/postgresql.conf
pg_ctl -D /srv/vet/a -l /srv/vet/a.log start > /dev/null
psql -q -c "CREATE DATABASE klinik"
psql -d klinik -q -c "CREATE TABLE randevular (id int PRIMARY KEY, hasta text, saat text)" -c "INSERT INTO randevular VALUES (1, 'Pamuk', '09:00'), (2, 'Karabaş', '09:30')"
pg_basebackup -D /srv/vet/b -R -c fast
pg_ctl -D /srv/vet/b -o "-p 5433" -l /srv/vet/b.log start -w > /dev/null
until [ "$(psql -Atc "SELECT state FROM pg_stat_replication")" = "streaming" ]; do sleep 0.2; done
psql -Atc "SELECT 'A (5432) replika mı: ' || pg_is_in_recovery()"
psql -p 5433 -Atc "SELECT 'B (5433) replika mı: ' || pg_is_in_recovery()"

# @example cokme error
pg_ctl -D /srv/vet/a -m immediate stop > /dev/null
psql -d klinik -c "SELECT 1" 2>&1 | grep -o 'Connection refused\|No such file or directory' | head -1
psql -p 5433 -d klinik -c "INSERT INTO randevular VALUES (3, 'Boncuk', '10:00')"

# @example terfi
psql -p 5433 -c "SELECT pg_promote()"
psql -p 5433 -c "SELECT pg_is_in_recovery(), timeline_id FROM pg_control_checkpoint()"
grep -E 'selected new timeline|archive recovery complete|ready to accept' /srv/vet/b.log | tail -3
psql -p 5433 -d klinik -c "INSERT INTO randevular VALUES (3, 'Boncuk', '10:00')"

# @example iki-birincil
pg_ctl -D /srv/vet/a -l /srv/vet/a.log start -w > /dev/null
psql -d klinik -c "INSERT INTO randevular VALUES (3, 'Zeytin', '10:00')"
psql -d klinik -Atc "SELECT 'A: ' || string_agg(id || ' ' || hasta, ', ' ORDER BY id) FROM randevular"
psql -p 5433 -d klinik -Atc "SELECT 'B: ' || string_agg(id || ' ' || hasta, ', ' ORDER BY id) FROM randevular"

# @example takip error
pg_ctl -D /srv/vet/a stop > /dev/null
touch /srv/vet/a/standby.signal
echo "primary_conninfo = 'port=5433'" >> /srv/vet/a/postgresql.auto.conf
pg_ctl -D /srv/vet/a -l /srv/vet/a2.log start > /dev/null
until grep -q 'is not a child\|forked off' /srv/vet/a2.log; do sleep 0.2; done
grep -m 1 'forked off' /srv/vet/a2.log | sed -E 's|[0-9A-F]+/[0-9A-F]{8}|X/XXXXXXXX|g'
pg_ctl -D /srv/vet/a stop > /dev/null 2>&1
exit 1

# @example rewind
pg_rewind --target-pgdata=/srv/vet/a --source-server="port=5433 dbname=postgres" -R 2>&1 | sed -E "s|[0-9A-F]+/[0-9A-F]{8}|X/XXXXXXXX|g"
pg_ctl -D /srv/vet/a -l /srv/vet/a3.log start -w > /dev/null
until [ "$(psql -p 5433 -Atc "SELECT state FROM pg_stat_replication")" = "streaming" ]; do sleep 0.2; done
grep -E "read-only connections|started streaming" /srv/vet/a3.log | sed -E "s|[0-9A-F]+/[0-9A-F]{8}|X/XXXXXXXX|g"
psql -Atc "SELECT 'A replika mı: ' || pg_is_in_recovery()"
psql -d klinik -Atc "SELECT 'A: ' || string_agg(id || ' ' || hasta, ', ' ORDER BY id) FROM randevular"

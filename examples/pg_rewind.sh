# pg_rewind: bringing an old primary back as a standby after failover.
# Tiyatro: ticket sales fail over to the standby; the old primary wrote a few more rows meanwhile.

# @example kur
#? Birincil (5433) ve ondan kurulan bekleme sunucusu (5434).
initdb -D /srv/tiyatro/a > /dev/null 2>&1
sed -i "1i host replication all 127.0.0.1/32 trust" /srv/tiyatro/a/pg_hba.conf
mkdir /srv/tiyatro/arsiv
cat >> /srv/tiyatro/a/postgresql.conf <<'CONF'
log_line_prefix = ''
archive_mode = on
archive_command = 'cp %p /srv/tiyatro/arsiv/%f'
restore_command = 'cp /srv/tiyatro/arsiv/%f %p'
CONF
pg_ctl -D /srv/tiyatro/a -l /srv/tiyatro/a.log -o "-p 5433" -w start > /dev/null
psql -p 5433 -qc "CREATE TABLE bilet (id int PRIMARY KEY, koltuk text)" -c "INSERT INTO bilet VALUES (1, 'A1'), (2, 'A2')"
pg_basebackup -h 127.0.0.1 -p 5433 -D /srv/tiyatro/b -R
pg_ctl -D /srv/tiyatro/b -l /srv/tiyatro/b.log -o "-p 5434" -w start > /dev/null
sleep 1
psql -p 5434 -Atc "SELECT count(*) || ' bilet, bekleme sunucusunda' FROM bilet"

# @example ayrilma
#? Failover: b birincil olur ve yeni satış alır.
pg_ctl -D /srv/tiyatro/b -w promote > /dev/null
psql -p 5434 -qc "INSERT INTO bilet VALUES (3, 'B1')"
#? Ama eski birincil a da hâlâ çalışıyordu ve bir satış daha aldı.
psql -p 5433 -qc "INSERT INTO bilet VALUES (4, 'C9')"
psql -p 5433 -Atc "SELECT 'a: ' || string_agg(koltuk, ', ' ORDER BY id) FROM bilet"
psql -p 5434 -Atc "SELECT 'b: ' || string_agg(koltuk, ', ' ORDER BY id) FROM bilet"

# @example dogrudan
#? a'yı doğrudan b'nin bekleme sunucusu yapmaya çalışır.
pg_ctl -D /srv/tiyatro/a -m fast -w stop > /dev/null
touch /srv/tiyatro/a/standby.signal
echo "primary_conninfo = 'host=127.0.0.1 port=5434'" >> /srv/tiyatro/a/postgresql.auto.conf
pg_ctl -D /srv/tiyatro/a -l /srv/tiyatro/a.log -o "-p 5433" -w start > /dev/null 2>&1
echo "pg_ctl çıkış kodu: $?"
grep -E "^(FATAL|DETAIL)" /srv/tiyatro/a.log | sed -E 's/[0-9A-F]+\/[0-9A-F]+/LSN/g'
pg_ctl -D /srv/tiyatro/a -m fast -w stop > /dev/null 2>&1
true

# @example kuru error
#? -n: her şeyi yapar ama hedef dizini değiştirmez.
pg_rewind -n -D /srv/tiyatro/a --source-server="host=127.0.0.1 port=5434 dbname=postgres" 2>&1 | sed -E 's/[0-9A-F]+\/[0-9A-F]+/LSN/g'
exit ${PIPESTATUS[0]}

# @example geri-sar
#? Asıl çalıştırma: -c eksik WAL'ı a'nın restore_command'ıyla arşivden alır; -R bekleme ayarlarını yazar.
pg_rewind -D /srv/tiyatro/a --source-server="host=127.0.0.1 port=5434 dbname=postgres" -c -R 2>&1 | sed -E 's/[0-9A-F]+\/[0-9A-F]+/LSN/g'
pg_ctl -D /srv/tiyatro/a -l /srv/tiyatro/a.log -o "-p 5433" -w start > /dev/null
sleep 2
psql -p 5433 -Atc "SELECT 'a: ' || string_agg(koltuk, ', ' ORDER BY id) || ', kurtarmada: ' || pg_is_in_recovery() FROM bilet"

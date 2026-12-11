# 19.6 Replication settings: where each one goes and when it takes effect.
# Havayolu: an airline's DBA reviews the replication settings of a primary and its standby.

# @example kur
initdb -D /srv/hava/birincil > /dev/null 2>&1
sed -i "1i host replication all 127.0.0.1/32 trust" /srv/hava/birincil/pg_hba.conf
echo "log_line_prefix = ''" >> /srv/hava/birincil/postgresql.conf
pg_ctl -D /srv/hava/birincil -l /srv/hava/birincil.log -o "-p 5433" -w start > /dev/null
pg_basebackup -h 127.0.0.1 -p 5433 -D /srv/hava/yedek -R
pg_ctl -D /srv/hava/yedek -l /srv/hava/yedek.log -o "-p 5434" -w start > /dev/null
sleep 1
psql -p 5433 -Atc "SELECT 'bekleme sunucusu bağlı: ' || count(*) FROM pg_stat_replication"

# @example baglam
#? Hangisi yeniden başlatma ister (postmaster), hangisi reload ile değişir (sighup)?
psql -p 5433 -c "SELECT name, setting, context FROM pg_settings WHERE category LIKE 'Replication%' ORDER BY context, name"

# @example reload
#? primary_conninfo reload ile değişir: WAL alıcı süreci kapanıp yeni ayarla yeniden başlar.
eski=$(psql -p 5434 -Atc "SELECT pid FROM pg_stat_wal_receiver")
echo "primary_conninfo = 'host=127.0.0.1 port=5433 application_name=yedek_istanbul'" >> /srv/hava/yedek/postgresql.auto.conf
psql -p 5434 -qc "SELECT pg_reload_conf()" > /dev/null
sleep 3
yeni=$(psql -p 5434 -Atc "SELECT pid FROM pg_stat_wal_receiver")
[ "$eski" != "$yeni" ] && echo "WAL alıcı yeni bir süreçle yeniden bağlandı"
psql -p 5433 -Atc "SELECT 'birincilin gördüğü ad: ' || application_name FROM pg_stat_replication"

# @example sender error
#? max_wal_senders dolarsa yeni bir replikasyon bağlantısı reddedilir.
pg_ctl -D /srv/hava/birincil -w stop > /dev/null
echo "max_wal_senders = 1" >> /srv/hava/birincil/postgresql.conf
pg_ctl -D /srv/hava/birincil -l /srv/hava/birincil.log -o "-p 5433" -w start > /dev/null
sleep 2
pg_basebackup -h 127.0.0.1 -p 5433 -D /srv/hava/ikinci 2>&1
st=$?
sed -i '/^max_wal_senders = 1/d' /srv/hava/birincil/postgresql.conf
exit $st

# @example slot error
#? max_replication_slots, var olan slot sayısının altına inerse sunucu başlamaz.
psql -p 5433 -qc "SELECT pg_create_physical_replication_slot('s' || g) FROM generate_series(1, 3) g" > /dev/null
pg_ctl -D /srv/hava/birincil -w stop > /dev/null
echo "max_replication_slots = 2" >> /srv/hava/birincil/postgresql.conf
: > /srv/hava/birincil.log
pg_ctl -D /srv/hava/birincil -l /srv/hava/birincil.log -o "-p 5433" -w start > /dev/null 2>&1
st=$?
grep -E '^(FATAL|HINT)' /srv/hava/birincil.log
exit $st

# 19.3 Connections and Authentication: a server with 6 connection slots,
# filled up by an application until only the reserved slots are left.

# @example kur
initdb -D /srv/cuzdan/data --auth-local=trust --auth-host=scram-sha-256 > /dev/null 2>&1
cat >> /srv/cuzdan/data/postgresql.conf <<'AYAR'
log_line_prefix = ''
max_connections = 6
superuser_reserved_connections = 2
reserved_connections = 1
AYAR
pg_ctl -D /srv/cuzdan/data -l /srv/cuzdan/sunucu.log start > /dev/null
psql -q -c "CREATE ROLE uygulama LOGIN" -c "CREATE ROLE izleme LOGIN IN ROLE pg_use_reserved_connections"
echo ok

# @example doldur
for i in 1 2 3; do
  psql -U uygulama -d postgres -c "SELECT pg_sleep(60)" > /dev/null 2>&1 &
done
sleep 2
psql -U postgres -c "SELECT usename, count(*) FROM pg_stat_activity WHERE backend_type = 'client backend' GROUP BY usename ORDER BY usename"

# @example uygulama-dorduncu error
psql -U uygulama -d postgres -c "SELECT 1"

# @example izleme
psql -U izleme -d postgres -Atc "SELECT 'izleme bağlandı'"

# @example izleme-ikinci error
psql -U izleme -d postgres -c "SELECT pg_sleep(60)" > /dev/null 2>&1 &
sleep 1
psql -U izleme -d postgres -c "SELECT 1"

# @example yonetici
psql -U postgres -Atc "SELECT 'postgres bağlandı'"

# @example tamamen-dolu error
for i in 1 2; do
  psql -U postgres -c "SELECT pg_sleep(60)" > /dev/null 2>&1 &
done
sleep 1
psql -U postgres -c "SELECT 1"

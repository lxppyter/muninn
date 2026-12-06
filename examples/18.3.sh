# 18.3 Starting the Database Server: a cluster on the default port 5432, started,
# broken and reached for real in the shell container.

# @example kur
initdb -D /srv/cuzdan/data --auth-local=peer --auth-host=scram-sha-256 > /dev/null
cat >> /srv/cuzdan/data/postgresql.conf <<'AYAR'
log_line_prefix = ''
listen_addresses = '127.0.0.1'
AYAR

# @example baslat
pg_ctl -D /srv/cuzdan/data -l /srv/cuzdan/sunucu.log start

# @example log
grep -E "listening|ready" /srv/cuzdan/sunucu.log

# @example ayni-port error
initdb -D /srv/cuzdan2/data --auth-local=peer --auth-host=scram-sha-256 > /dev/null
cat >> /srv/cuzdan2/data/postgresql.conf <<'AYAR'
log_line_prefix = ''
listen_addresses = '127.0.0.1'
AYAR
pg_ctl -D /srv/cuzdan2/data -l /srv/cuzdan2/sunucu.log start

# @example ayni-port-log
cat /srv/cuzdan2/sunucu.log

# @example reddedildi error
psql -h 127.0.0.1 -p 5999 -c 'SELECT 1'

# @example soket error
psql -p 5999 -c 'SELECT 1'

# @example dinlemiyor error
psql -h ::1 -c 'SELECT 1'

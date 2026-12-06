# 18.5 Shutting Down the Server: smart, fast and immediate shutdown on a real
# server, with an open session that does not end by itself.

# @example kur
initdb -D /srv/kargo/data --auth-local=peer --auth-host=scram-sha-256 > /dev/null
cat >> /srv/kargo/data/postgresql.conf <<'AYAR'
log_line_prefix = ''
listen_addresses = '127.0.0.1'
AYAR
pg_ctl -D /srv/kargo/data -l /srv/kargo/sunucu.log start > /dev/null

# @example oturum
psql -c "SELECT pg_sleep(600)" > /srv/kargo/oturum.log 2>&1 &
sleep 1
psql -Atc "SELECT count(*) FROM pg_stat_activity WHERE query LIKE 'SELECT pg_sleep%'"

# @example smart error
pg_ctl -D /srv/kargo/data stop -m smart -t 5

# @example smart-yeni error
psql -c 'SELECT 1'

# @example fast
pg_ctl -D /srv/kargo/data stop -m fast

# @example fast-oturum
cat /srv/kargo/oturum.log

# @example fast-log
grep -E "received|aborting|database system is" /srv/kargo/sunucu.log

# @example immediate
pg_ctl -D /srv/kargo/data -l /srv/kargo/sunucu2.log start > /dev/null
psql -c "CREATE TABLE gonderiler AS SELECT g AS id FROM generate_series(1, 100000) AS g"
pg_ctl -D /srv/kargo/data stop -m immediate

# @example kurtarma
pg_ctl -D /srv/kargo/data -l /srv/kargo/sunucu3.log start > /dev/null
grep -E "not properly|redo starts|ready" /srv/kargo/sunucu3.log
psql -Atc "SELECT count(*) FROM gonderiler"

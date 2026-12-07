# 20.15 Authentication Problems: the common connection errors, what the client
# sees, and what the server log says. Passwords here are throwaway test values.

# @example kur
initdb -D /srv/cuzdan/data > /dev/null 2>&1
cat >> /srv/cuzdan/data/postgresql.conf <<'AYAR'
log_line_prefix = ''
log_connections = 'authentication,authorization'
AYAR
cat > /srv/cuzdan/data/pg_hba.conf <<'HBA'
# TYPE  DATABASE  USER      ADDRESS       METHOD
local   all       postgres                peer
host    all       all       127.0.0.1/32  scram-sha-256
HBA
pg_ctl -D /srv/cuzdan/data -l /srv/cuzdan/sunucu.log start > /dev/null
psql -q <<'SQL'
CREATE DATABASE cuzdan;
CREATE DATABASE muhasebe;
REVOKE CONNECT ON DATABASE muhasebe FROM PUBLIC;
CREATE ROLE odeme LOGIN PASSWORD 'deneme-odeme';
CREATE ROLE arsiv NOLOGIN PASSWORD 'deneme-arsiv';
CREATE ROLE kasa LOGIN PASSWORD 'deneme-kasa' CONNECTION LIMIT 1;
SQL
echo hazır

# @example basarili
PGPASSWORD=deneme-odeme psql "host=127.0.0.1 dbname=cuzdan user=odeme" -Atc "SELECT current_user || ' @ ' || current_database()"
grep -oE "LOG:  connection (authenticated|authorized).*odeme.*" /srv/cuzdan/sunucu.log

# @example baglanamiyor error
PGPASSWORD=deneme-odeme psql "host=127.0.0.1 port=5433 dbname=cuzdan user=odeme" -c "SELECT 1"

# @example kayit-yok error
PGPASSWORD=deneme-odeme psql "host=::1 dbname=cuzdan user=odeme" -c "SELECT 1"

# @example rol-yok error
PGPASSWORD=deneme-odeme psql "host=127.0.0.1 dbname=cuzdan user=odemee" -c "SELECT 1"

# @example db-yok error
PGPASSWORD=deneme-odeme psql "host=127.0.0.1 dbname=cuzdn user=odeme" -c "SELECT 1"

# @example nologin error
PGPASSWORD=deneme-arsiv psql "host=127.0.0.1 dbname=cuzdan user=arsiv" -c "SELECT 1"

# @example connect error
PGPASSWORD=deneme-odeme psql "host=127.0.0.1 dbname=muhasebe user=odeme" -c "SELECT 1"

# @example limit error
PGPASSWORD=deneme-kasa psql "host=127.0.0.1 dbname=cuzdan user=kasa" -c "SELECT pg_sleep(3)" > /dev/null &
sleep 1
PGPASSWORD=deneme-kasa psql "host=127.0.0.1 dbname=cuzdan user=kasa" -c "SELECT 1"
status=$?
wait
exit $status

# @example log
grep -oE "(FATAL|DETAIL):.*" /srv/cuzdan/sunucu.log | grep -vE "database system"

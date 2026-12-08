# 27.1 Standard Unix Tools: ps shows every PostgreSQL process with a title
# (cluster_name prefix, auxiliary processes, client backends with user,
# database, host and state), an idle-in-transaction session, a running
# statement, and a backend waiting on a lock ("waiting").

# @example kur
initdb -D /srv/sayfa/veri > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/sayfa/veri/postgresql.conf
echo "cluster_name = 'kitapci'" >> /srv/sayfa/veri/postgresql.conf
pg_ctl -D /srv/sayfa/veri -l /srv/sayfa/veri.log start > /dev/null
psql -q -c "CREATE DATABASE sayfa"
psql -d sayfa -q -c "CREATE TABLE stok (isbn text PRIMARY KEY, adet int)" -c "INSERT INTO stok VALUES ('978-975-0', 3)"
ps -o args= --ppid "$(head -1 /srv/sayfa/veri/postmaster.pid)" | sort
ps -o args= -p "$(head -1 /srv/sayfa/veri/postmaster.pid)"

# @example oturumlar
(echo "BEGIN; UPDATE stok SET adet = adet - 1;"; sleep 4; echo "COMMIT;") | psql -d sayfa > /dev/null 2>&1 &
sleep 1
psql -d sayfa -c "UPDATE stok SET adet = 10" > /dev/null 2>&1 &
psql -d sayfa -c "SELECT pg_sleep(3)" > /dev/null 2>&1 &
sleep 1
ps -o args= --ppid "$(head -1 /srv/sayfa/veri/postmaster.pid)" | grep 'sayfa \[local\]' | sort
wait

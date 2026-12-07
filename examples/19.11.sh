# 19.11 Client Connection Defaults: session timeouts that end the session.

# @example kur
initdb -D /srv/sayfa/data --auth-local=trust --auth-host=scram-sha-256 > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/sayfa/data/postgresql.conf
pg_ctl -D /srv/sayfa/data -l /srv/sayfa/sunucu.log start > /dev/null
psql -q -c "CREATE TABLE kitaplar (id int PRIMARY KEY, stok int NOT NULL)" -c "INSERT INTO kitaplar VALUES (1, 12)"
echo ok

# @example bosta-islem error
psql -q <<'SQL'
SET idle_in_transaction_session_timeout = '1s';
BEGIN;
UPDATE kitaplar SET stok = stok - 1 WHERE id = 1;
\! sleep 2
SELECT stok FROM kitaplar WHERE id = 1;
SQL

# @example sonuc
psql -Atc "SELECT stok FROM kitaplar WHERE id = 1"
grep -oE "FATAL:.*" /srv/sayfa/sunucu.log

# @example islem-suresi error
psql -q <<'SQL'
SET transaction_timeout = '1s';
BEGIN;
SELECT pg_sleep(0.6);
SELECT pg_sleep(0.6);
SQL

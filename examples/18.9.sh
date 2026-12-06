# 18.9 Secure TCP/IP Connections with SSL: a self-signed certificate, a server
# that refuses unencrypted connections, and what each sslmode checks.

# @example kur
initdb -D /srv/vet/data > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/vet/data/postgresql.conf
echo ok

# @example sertifika
cd /srv/vet/data
openssl req -new -x509 -days 365 -nodes -subj "/CN=db.patili.test" \
  -keyout server.key -out server.crt 2> /dev/null
chmod 600 server.key
openssl x509 -in server.crt -noout -subject -issuer

# @example ayar
cat >> /srv/vet/data/postgresql.conf <<'AYAR'
ssl = on
ssl_cert_file = 'server.crt'
ssl_key_file = 'server.key'
AYAR
cat > /srv/vet/data/pg_hba.conf <<'HBA'
local      all  all                peer
hostssl    all  all  127.0.0.1/32  trust
hostnossl  all  all  127.0.0.1/32  reject
HBA
pg_ctl -D /srv/vet/data -l /srv/vet/sunucu.log start

# @example baglan
psql "host=127.0.0.1 dbname=postgres" -c "SELECT ssl, version, cipher FROM pg_stat_ssl WHERE pid = pg_backend_pid()"

# @example sifresiz error
psql "host=127.0.0.1 dbname=postgres sslmode=disable" -c "SELECT 1"

# @example kok-yok error
psql "host=127.0.0.1 dbname=postgres sslmode=verify-full" -c "SELECT 1"

# @example ad-uyusmuyor error
psql "host=127.0.0.1 dbname=postgres sslmode=verify-full sslrootcert=/srv/vet/data/server.crt" -c "SELECT 1"

# @example dogrulandi
psql "host=db.patili.test hostaddr=127.0.0.1 dbname=postgres sslmode=verify-full sslrootcert=/srv/vet/data/server.crt" \
  -c "SELECT ssl, version FROM pg_stat_ssl WHERE pid = pg_backend_pid()"

# @example kimler
psql "host=127.0.0.1 dbname=postgres application_name=uygulama" -c "SELECT pg_sleep(3)" > /dev/null &
sleep 1
psql -c "SELECT a.application_name, a.client_addr, s.ssl, s.version
FROM pg_stat_activity a JOIN pg_stat_ssl s USING (pid)
WHERE a.backend_type = 'client backend' ORDER BY a.application_name"
wait

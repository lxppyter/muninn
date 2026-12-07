# 20.11 Certificate Authentication: a small certificate authority, client
# certificates whose CN is the role name, and what the server checks.

# @example kur
mkdir -p /srv/sayfa/ca /srv/sayfa/istemci
cd /srv/sayfa/ca
# The bookshop's own certificate authority.
openssl req -new -x509 -days 365 -nodes -subj "/CN=Sayfa Kok CA" \
  -keyout ca.key -out ca.crt 2> /dev/null
# The server certificate, signed by that authority.
openssl req -new -nodes -subj "/CN=db.sayfa.test" \
  -keyout server.key -out server.csr 2> /dev/null
openssl x509 -req -in server.csr -CA ca.crt -CAkey ca.key -CAcreateserial \
  -days 365 -out server.crt 2> /dev/null
initdb -D /srv/sayfa/data > /dev/null 2>&1
cp server.crt server.key ca.crt /srv/sayfa/data/
chmod 600 /srv/sayfa/data/server.key
cat >> /srv/sayfa/data/postgresql.conf <<'AYAR'
log_line_prefix = ''
ssl = on
ssl_cert_file = 'server.crt'
ssl_key_file = 'server.key'
ssl_ca_file = 'ca.crt'
AYAR
cat > /srv/sayfa/data/pg_hba.conf <<'HBA'
# TYPE   DATABASE  USER  ADDRESS       METHOD
local    all       all                 peer
hostssl  all       all   127.0.0.1/32  cert
HBA
pg_ctl -D /srv/sayfa/data -l /srv/sayfa/sunucu.log start > /dev/null
psql -q -c "CREATE ROLE depo LOGIN" -c "CREATE ROLE rapor LOGIN"
psql -c "SELECT line_number AS satir, type, auth_method FROM pg_hba_file_rules"

# @example istemci
cd /srv/sayfa/ca
openssl req -new -nodes -subj "/CN=depo" \
  -keyout /srv/sayfa/istemci/depo.key -out depo.csr 2> /dev/null
openssl x509 -req -in depo.csr -CA ca.crt -CAkey ca.key -CAcreateserial \
  -days 365 -out /srv/sayfa/istemci/depo.crt 2> /dev/null
chmod 600 /srv/sayfa/istemci/depo.key
openssl x509 -in /srv/sayfa/istemci/depo.crt -noout -subject -issuer

# @example baglan
psql "host=db.sayfa.test hostaddr=127.0.0.1 dbname=postgres user=depo
      sslmode=verify-full sslrootcert=/srv/sayfa/ca/ca.crt
      sslcert=/srv/sayfa/istemci/depo.crt sslkey=/srv/sayfa/istemci/depo.key" \
  -c "SELECT current_user, system_user, s.client_dn
      FROM pg_stat_ssl s WHERE s.pid = pg_backend_pid()"

# @example sertifikasiz error
psql "host=db.sayfa.test hostaddr=127.0.0.1 dbname=postgres user=depo
      sslmode=verify-full sslrootcert=/srv/sayfa/ca/ca.crt" -c "SELECT 1"

# @example rapor error
psql "host=db.sayfa.test hostaddr=127.0.0.1 dbname=postgres user=rapor
      sslmode=verify-full sslrootcert=/srv/sayfa/ca/ca.crt
      sslcert=/srv/sayfa/istemci/depo.crt sslkey=/srv/sayfa/istemci/depo.key" -c "SELECT 1"

# @example log
grep -oE "(FATAL|DETAIL|LOG):.*" /srv/sayfa/sunucu.log | grep -vE "database system|listening|starting|ready" | tail -n 5

# @example yabanci error
cd /srv/sayfa/istemci
# A certificate with the right name, signed by nobody the server trusts.
openssl req -new -x509 -days 365 -nodes -subj "/CN=depo" \
  -keyout sahte.key -out sahte.crt 2> /dev/null
chmod 600 sahte.key
psql "host=db.sayfa.test hostaddr=127.0.0.1 dbname=postgres user=depo
      sslmode=verify-full sslrootcert=/srv/sayfa/ca/ca.crt
      sslcert=sahte.crt sslkey=sahte.key" -c "SELECT 1"

# @example yabanci-log
grep -oE "(FATAL|LOG):.*" /srv/sayfa/sunucu.log | grep -iE "ssl|certificate" | tail -n 1

# @example harita
cd /srv/sayfa/ca
openssl req -new -nodes -subj "/CN=depo-02" \
  -keyout /srv/sayfa/istemci/depo-02.key -out depo-02.csr 2> /dev/null
openssl x509 -req -in depo-02.csr -CA ca.crt -CAkey ca.key -CAcreateserial \
  -days 365 -out /srv/sayfa/istemci/depo-02.crt 2> /dev/null
chmod 600 /srv/sayfa/istemci/depo-02.key
echo 'sayfa  /^(.*)-[0-9]+$  \1' >> /srv/sayfa/data/pg_ident.conf
sed -i 's|127.0.0.1/32  cert$|127.0.0.1/32  cert map=sayfa|' /srv/sayfa/data/pg_hba.conf
psql -Atc "SELECT pg_reload_conf()"
sleep 1
psql "host=db.sayfa.test hostaddr=127.0.0.1 dbname=postgres user=depo
      sslmode=verify-full sslrootcert=/srv/sayfa/ca/ca.crt
      sslcert=/srv/sayfa/istemci/depo-02.crt sslkey=/srv/sayfa/istemci/depo-02.key" \
  -Atc "SELECT current_user || ' <- ' || system_user"

# @example anahtar error
chmod 644 /srv/sayfa/istemci/depo.key
psql "host=db.sayfa.test hostaddr=127.0.0.1 dbname=postgres user=depo
      sslmode=verify-full sslrootcert=/srv/sayfa/ca/ca.crt
      sslcert=/srv/sayfa/istemci/depo.crt sslkey=/srv/sayfa/istemci/depo.key" -c "SELECT 1"

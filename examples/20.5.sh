# 20.5 Password Authentication: SCRAM and MD5 secrets, the same client error
# for different causes, expired passwords and the password file.
# The passwords here are throwaway test values.

# @example kur
initdb -D /srv/cuzdan/data --auth-local=peer > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/cuzdan/data/postgresql.conf
cat > /srv/cuzdan/data/pg_hba.conf <<'HBA'
# TYPE  DATABASE  USER      ADDRESS        METHOD
local   all       postgres                 peer
host    all       all       127.0.0.1/32   scram-sha-256
HBA
pg_ctl -D /srv/cuzdan/data -l /srv/cuzdan/sunucu.log start > /dev/null
psql -q -c "CREATE ROLE odeme LOGIN PASSWORD 'deneme-odeme'"
psql -c "SELECT rolname, left(rolpassword, 19) AS saklanan FROM pg_authid WHERE rolname = 'odeme'"

# @example dogru
PGPASSWORD=deneme-odeme psql -h 127.0.0.1 -U odeme -d postgres -Atc "SELECT 'odeme bağlandı'"

# @example yanlis error
PGPASSWORD=yanlis-sifre psql -h 127.0.0.1 -U odeme -d postgres -c "SELECT 1"

# @example sifresiz error
psql -w -h 127.0.0.1 -U odeme -d postgres -c "SELECT 1"

# @example md5
psql -q -c "SET password_encryption = 'md5'" -c "CREATE ROLE kasa LOGIN PASSWORD 'deneme-kasa'"
psql -c "SELECT rolname, left(rolpassword, 19) AS saklanan FROM pg_authid WHERE rolpassword IS NOT NULL ORDER BY rolname"

# @example md5-baglan error
PGPASSWORD=deneme-kasa psql -h 127.0.0.1 -U kasa -d postgres -c "SELECT 1"

# @example md5-duzelt
psql -c "SELECT rolname FROM pg_authid WHERE rolpassword LIKE 'md5%'"
psql -q -c "ALTER ROLE kasa PASSWORD 'deneme-kasa'"
PGPASSWORD=deneme-kasa psql -h 127.0.0.1 -U kasa -d postgres -Atc "SELECT 'kasa bağlandı'"

# @example suresi-dolmus error
psql -q -c "ALTER ROLE kasa VALID UNTIL '2026-01-01'"
PGPASSWORD=deneme-kasa psql -h 127.0.0.1 -U kasa -d postgres -c "SELECT 1"

# @example log
grep -A1 "FATAL:  password authentication failed" /srv/cuzdan/sunucu.log | grep -oE "DETAIL:.*"

# @example pgpass
echo "127.0.0.1:5432:postgres:odeme:deneme-odeme" > /srv/cuzdan/pgpass
chmod 644 /srv/cuzdan/pgpass
PGPASSFILE=/srv/cuzdan/pgpass psql -w -h 127.0.0.1 -U odeme -d postgres -Atc "SELECT 'bağlandı'"
chmod 600 /srv/cuzdan/pgpass
PGPASSFILE=/srv/cuzdan/pgpass psql -w -h 127.0.0.1 -U odeme -d postgres -Atc "SELECT 'bağlandı'"

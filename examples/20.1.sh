# 20.1 The pg_hba.conf File: first match wins, reload, pg_hba_file_rules,
# and a typo that keeps the old rules.

# @example kur
initdb -D /srv/otel/data --auth-local=trust > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/otel/data/postgresql.conf
cat > /srv/otel/data/pg_hba.conf <<'HBA'
# TYPE  DATABASE  USER        ADDRESS        METHOD
local   all       postgres                   trust
host    otel      resepsiyon  127.0.0.1/32   trust
host    all       all         127.0.0.1/32   reject
HBA
pg_ctl -D /srv/otel/data -l /srv/otel/sunucu.log start > /dev/null
psql -q -c "CREATE ROLE resepsiyon LOGIN" -c "CREATE ROLE muhasebe LOGIN" -c "CREATE DATABASE otel"
psql -c "SELECT line_number AS satir, type, database, user_name, address, auth_method FROM pg_hba_file_rules ORDER BY line_number"

# @example resepsiyon
psql -h 127.0.0.1 -U resepsiyon -d otel -Atc "SELECT current_user || ' → ' || current_database()"

# @example resepsiyon-postgres error
psql -h 127.0.0.1 -U resepsiyon -d postgres -c "SELECT 1"

# @example muhasebe error
psql -h 127.0.0.1 -U muhasebe -d otel -c "SELECT 1"

# @example ipv6 error
psql -h ::1 -U resepsiyon -d otel -c "SELECT 1"

# @example sona-ekle error
echo "host    otel      muhasebe    127.0.0.1/32   trust" >> /srv/otel/data/pg_hba.conf
psql -c "SELECT line_number AS satir, database, user_name, auth_method FROM pg_hba_file_rules ORDER BY line_number"
psql -Atc "SELECT pg_reload_conf()"
sleep 1
psql -h 127.0.0.1 -U muhasebe -d otel -c "SELECT 1"

# @example siraya-koy
cat > /srv/otel/data/pg_hba.conf <<'HBA'
# TYPE  DATABASE  USER        ADDRESS        METHOD
local   all       postgres                   trust
host    otel      resepsiyon  127.0.0.1/32   trust
host    otel      muhasebe    127.0.0.1/32   trust
host    all       all         127.0.0.1/32   reject
HBA
psql -Atc "SELECT pg_reload_conf()"
sleep 1
psql -h 127.0.0.1 -U muhasebe -d otel -Atc "SELECT current_user || ' → ' || current_database()"

# @example yazim-hatasi
sed -i 's/muhasebe    127.0.0.1\/32   trust/muhasebe    127.0.0.1\/32   trsut/' /srv/otel/data/pg_hba.conf
psql -c "SELECT line_number AS satir, user_name, auth_method, error FROM pg_hba_file_rules WHERE error IS NOT NULL OR user_name = '{muhasebe}'"
psql -Atc "SELECT pg_reload_conf()"
sleep 1
grep -oE "(LOG|WARNING):.*" /srv/otel/sunucu.log | tail -n 3
psql -h 127.0.0.1 -U muhasebe -d otel -Atc "SELECT 'muhasebe hâlâ bağlanabiliyor'"

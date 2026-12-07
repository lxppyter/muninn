# 21.2 Role Attributes: CREATEDB, CREATEROLE and its limits since PostgreSQL 16,
# SUPERUSER, and NOLOGIN not ending sessions that are already open.

# @example kur
initdb -D /srv/market/data > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/market/data/postgresql.conf
pg_ctl -D /srv/market/data -l /srv/market/sunucu.log start > /dev/null
psql -q -c "CREATE USER hasan" -c "CREATE USER kasa" -c "CREATE USER muhasebe"
psql -c "SELECT rolname, rolsuper, rolcreatedb, rolcreaterole, rolcanlogin, rolreplication, rolbypassrls
FROM pg_roles WHERE rolname IN ('postgres', 'hasan', 'kasa') ORDER BY oid"

# @example createdb-yok error
psql -U hasan -d postgres -c "CREATE DATABASE kampanya"

# @example createdb
psql -c "ALTER ROLE hasan CREATEDB"
psql -U hasan -d postgres -c "CREATE DATABASE kampanya"
psql -Atc "SELECT datname || ' sahibi: ' || pg_get_userbyid(datdba) FROM pg_database WHERE datname = 'kampanya'"

# @example createrole
psql -c "ALTER ROLE hasan CREATEROLE"
psql -U hasan -d postgres -c "CREATE USER stajyer"
psql -Atc "SELECT m.rolname AS rol, u.rolname AS uye, a.admin_option, g.rolname AS veren
FROM pg_auth_members a
JOIN pg_roles m ON m.oid = a.roleid
JOIN pg_roles u ON u.oid = a.member
JOIN pg_roles g ON g.oid = a.grantor
WHERE m.rolname = 'stajyer'"

# @example createrole-sinir error
psql -U hasan -d postgres -c "CREATE USER yedek REPLICATION"

# @example baskasi error
psql -U hasan -d postgres -c "ALTER ROLE muhasebe CREATEDB"

# @example superuser error
psql -U hasan -d postgres -c "CREATE USER patron SUPERUSER"

# @example nologin
psql -U kasa -d postgres -c "SELECT pg_sleep(4)" > /dev/null 2> /srv/market/kasa.err &
sleep 1
psql -c "ALTER ROLE kasa NOLOGIN"
psql -U kasa -d postgres -c "SELECT 1"
psql -Atc "SELECT 'hâlâ açık: ' || usename || ', ' || state FROM pg_stat_activity WHERE usename = 'kasa'"
psql -Atc "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE usename = 'kasa'"
wait
head -n 1 /srv/market/kasa.err
psql -Atc "SELECT count(*) || ' oturum' FROM pg_stat_activity WHERE usename = 'kasa'"

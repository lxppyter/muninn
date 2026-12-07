# 21.1 Database Roles: roles belong to the whole cluster, CREATE ROLE versus
# CREATE USER and createuser, psql's \du, and unquoted names folding to lower case.

# @example kur
initdb -D /srv/mimar/data > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/mimar/data/postgresql.conf
pg_ctl -D /srv/mimar/data -l /srv/mimar/sunucu.log start > /dev/null
psql -c "SELECT oid, rolname, rolsuper, rolcanlogin FROM pg_roles WHERE rolname !~ '^pg_'" \
     -c "SELECT count(*) AS on_tanimli_roller FROM pg_roles WHERE rolname ~ '^pg_'"

# @example olustur
psql -c "CREATE ROLE zeynep" -c "CREATE USER kerem"
psql -c "SELECT rolname, rolcanlogin FROM pg_roles WHERE rolname IN ('zeynep', 'kerem') ORDER BY rolname"

# @example zeynep error
psql -U zeynep -d postgres -c "SELECT 1"

# @example createuser
createuser --echo --login selin

# @example du
psql -c '\du'

# @example kume
psql -q -c "CREATE DATABASE projeler" -c "CREATE DATABASE muhasebe"
psql -d projeler -Atc "SELECT current_database() || ': ' || string_agg(rolname, ', ' ORDER BY rolname) FROM pg_roles WHERE rolname IN ('zeynep', 'kerem', 'selin')"
psql -d muhasebe -Atc "SELECT current_database() || ': ' || string_agg(rolname, ', ' ORDER BY rolname) FROM pg_roles WHERE rolname IN ('zeynep', 'kerem', 'selin')"

# @example tekrar error
psql -d muhasebe -c "CREATE ROLE kerem"

# @example paylasilan
psql -c "SELECT relname, relisshared FROM pg_class WHERE relname IN ('pg_authid', 'pg_database', 'pg_class') ORDER BY relname"

# @example buyuk-harf error
psql -c "CREATE ROLE Mert LOGIN"
psql -Atc "SELECT rolname FROM pg_roles WHERE rolname ILIKE 'mert'"
psql -U Mert -d postgres -c "SELECT 1"

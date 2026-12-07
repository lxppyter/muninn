# 21.4 Dropping Roles: a role that owns objects in several databases cannot be
# dropped; REASSIGN OWNED and DROP OWNED must run in every database.

# @example kur
initdb -D /srv/terzi/data > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/terzi/data/postgresql.conf
pg_ctl -D /srv/terzi/data -l /srv/terzi/sunucu.log start > /dev/null
psql -q <<'SQL'
CREATE ROLE usta NOLOGIN;
CREATE USER derya;
CREATE DATABASE atolye OWNER usta;
CREATE DATABASE muhasebe OWNER usta;
CREATE DATABASE kampanya OWNER derya;
SQL
for db in atolye muhasebe; do
  psql -q -d $db -c "GRANT CREATE ON SCHEMA public TO derya"
done
psql -q -d atolye -c "CREATE TABLE musteriler (id int PRIMARY KEY, ad text)" \
                  -c "GRANT SELECT ON musteriler TO derya"
psql -q -U derya -d atolye -c "CREATE TABLE olculer (musteri_id int, bel int, boy int)" \
                           -c "CREATE VIEW buyuk_beden AS SELECT * FROM olculer WHERE bel > 100"
psql -q -U derya -d muhasebe -c "CREATE TABLE kumas_alimlari (tarih date, metre numeric)"
for db in atolye muhasebe; do
  psql -d $db -Atc "SELECT current_database() || ': ' || string_agg(c.relname || ' (' || pg_get_userbyid(c.relowner) || ')', ', ' ORDER BY c.relname)
    FROM pg_class c WHERE c.relnamespace = 'public'::regnamespace"
done

# @example drop error
psql -d atolye -c "DROP ROLE derya"

# @example tek-db error
psql -v ON_ERROR_STOP=1 -d atolye <<'SQL'
REASSIGN OWNED BY derya TO usta;
DROP OWNED BY derya;
DROP ROLE derya;
SQL

# @example atolye-sonra
psql -d atolye -Atc "SELECT string_agg(c.relname || ' (' || pg_get_userbyid(c.relowner) || ')', ', ' ORDER BY c.relname)
  FROM pg_class c WHERE c.relnamespace = 'public'::regnamespace"
psql -d atolye -Atc "SELECT 'musteriler yetkileri: ' || array_to_string(relacl, ', ') FROM pg_class WHERE relname = 'musteriler'"
psql -Atc "SELECT 'kampanya sahibi: ' || pg_get_userbyid(datdba) FROM pg_database WHERE datname = 'kampanya'"

# @example her-db
for db in muhasebe kampanya postgres; do
  psql -q -d $db -c "REASSIGN OWNED BY derya TO usta" -c "DROP OWNED BY derya"
done
psql -c "DROP ROLE derya"
psql -d muhasebe -Atc "SELECT string_agg(c.relname || ' (' || pg_get_userbyid(c.relowner) || ')', ', ')
  FROM pg_class c WHERE c.relnamespace = 'public'::regnamespace"

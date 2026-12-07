# 21.3 Role Membership: group roles, GRANT role TO role with the INHERIT, SET
# and ADMIN options, SET ROLE, and attributes that are not inherited.

# @example kur
initdb -D /srv/saglik/data > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/saglik/data/postgresql.conf
pg_ctl -D /srv/saglik/data -l /srv/saglik/sunucu.log start > /dev/null
psql -q <<'SQL'
CREATE TABLE hastalar (id int PRIMARY KEY, ad text NOT NULL);
CREATE TABLE receteler (id int PRIMARY KEY, hasta_id int REFERENCES hastalar, ilac text NOT NULL);
INSERT INTO hastalar VALUES (1, 'Ayten Kara'), (2, 'Murat Öz');
INSERT INTO receteler VALUES (1, 1, 'Amoksisilin');
-- Group roles: no login, they only collect privileges.
CREATE ROLE doktorlar NOLOGIN;
CREATE ROLE hemsireler NOLOGIN;
GRANT SELECT ON hastalar TO doktorlar, hemsireler;
GRANT SELECT, INSERT ON receteler TO doktorlar;
GRANT CREATE ON SCHEMA public TO doktorlar;
-- People.
CREATE USER dr_elif;
CREATE USER hem_can;
GRANT doktorlar TO dr_elif;
GRANT hemsireler TO hem_can;
SQL
psql -c '\drg'

# @example doktor
psql -U dr_elif -d postgres -c "INSERT INTO receteler VALUES (2, 2, 'Parasetamol')" \
  -c "SELECT r.id, h.ad, r.ilac FROM receteler r JOIN hastalar h ON h.id = r.hasta_id ORDER BY r.id"

# @example hemsire error
psql -U hem_can -d postgres -c "SELECT count(*) FROM hastalar" -c "SELECT count(*) FROM receteler"

# @example set-role
psql -U dr_elif -d postgres <<'SQL'
CREATE TABLE kisisel_not (metin text);
SET ROLE doktorlar;
SELECT session_user, current_user;
CREATE TABLE vardiya_notu (metin text);
RESET ROLE;
SELECT tablename, tableowner FROM pg_tables WHERE tablename IN ('kisisel_not', 'vardiya_notu') ORDER BY tablename;
SQL

# @example set-yok error
psql -U hem_can -d postgres -c "SET ROLE doktorlar"

# @example inherit-false
psql -q -c "CREATE USER stajyer" -c "GRANT hemsireler TO stajyer WITH INHERIT FALSE"
psql -U stajyer -d postgres <<'SQL'
SELECT count(*) FROM hastalar;
SET ROLE hemsireler;
SELECT count(*) FROM hastalar;
SQL

# @example set-false
psql -q -c "CREATE USER denetci" -c "GRANT doktorlar TO denetci WITH SET FALSE"
psql -U denetci -d postgres <<'SQL'
SELECT count(*) AS recete FROM receteler;
SET ROLE doktorlar;
SQL

# @example drg
psql -c '\drg'

# @example admin-yok error
psql -q -c "CREATE USER dr_onur"
psql -U dr_elif -d postgres -c "GRANT doktorlar TO dr_onur"

# @example admin error
psql -q -c "CREATE USER bashekim" -c "GRANT doktorlar TO bashekim WITH ADMIN TRUE, INHERIT FALSE, SET FALSE"
psql -U bashekim -d postgres -c "GRANT doktorlar TO dr_onur" -c "SELECT count(*) FROM receteler"

# @example ozellik error
psql -q -c "CREATE ROLE yonetim NOLOGIN CREATEDB" -c "GRANT yonetim TO dr_elif"
psql -U dr_elif -d postgres -Atc "SELECT pg_has_role('dr_elif', 'yonetim', 'USAGE')"
psql -U dr_elif -d postgres -c "CREATE DATABASE poliklinik"

# @example ozellik-set
psql -U dr_elif -d postgres -c "SET ROLE yonetim" -c "CREATE DATABASE poliklinik"
psql -Atc "SELECT 'poliklinik sahibi: ' || pg_get_userbyid(datdba) FROM pg_database WHERE datname = 'poliklinik'"

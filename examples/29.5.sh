# 29.5 Column Lists: publishing only some columns of a patient table (no
# national ID, no phone), a subscriber table with just those columns, a column
# list that leaves out the replica identity refused at UPDATE time, and
# generated columns: not published by default, published with
# publish_generated_columns = stored.

# @example kur
initdb -D /srv/asm/merkez > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/asm/merkez/postgresql.conf
pg_ctl -D /srv/asm/merkez -l /srv/asm/merkez.log start > /dev/null
psql -q -c "CREATE DATABASE asm"
psql -d asm -q <<'SQL'
CREATE TABLE hastalar (id int PRIMARY KEY, ad text, tc_kimlik text, telefon text, kan_grubu text, il text);
INSERT INTO hastalar VALUES
  (1, 'Ahmet Yılmaz', '10000000146', '0532 000 00 01', 'A Rh+', 'Ankara'),
  (2, 'Zehra Şahin', '10000000220', '0532 000 00 02', '0 Rh-', 'Konya');
SQL
psql -d asm -c "CREATE PUBLICATION istatistik FOR TABLE hastalar (id, kan_grubu, il)"
psql -d asm -c "\dRp+ istatistik" | sed -n '/^Tables/,$p'
initdb -D /srv/asm/bakanlik > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/asm/bakanlik/postgresql.conf
pg_ctl -D /srv/asm/bakanlik -o "-p 5433" -l /srv/asm/bakanlik.log start -w > /dev/null
psql -p 5433 -q -c "CREATE DATABASE rapor"
psql -p 5433 -d rapor -q -c "CREATE TABLE hastalar (id int PRIMARY KEY, kan_grubu text, il text)"
psql -p 5433 -d rapor -c "CREATE SUBSCRIPTION istatistik_abone CONNECTION 'port=5432 dbname=asm' PUBLICATION istatistik"
until [ "$(psql -p 5433 -d rapor -Atc "SELECT bool_and(srsubstate = 'r') FROM pg_subscription_rel")" = "t" ]; do sleep 0.2; done
psql -p 5433 -d rapor -c "SELECT * FROM hastalar ORDER BY id"

# @example degisiklik
psql -d asm -c "INSERT INTO hastalar VALUES (3, 'Murat Can', '10000000394', '0532 000 00 03', 'B Rh+', 'İzmir')" -c "UPDATE hastalar SET telefon = '0532 000 00 11', il = 'Eskişehir' WHERE id = 1"
until [ "$(psql -p 5433 -d rapor -Atc "SELECT il FROM hastalar WHERE id = 1")" = "Eskişehir" ]; do sleep 0.2; done
psql -p 5433 -d rapor -c "SELECT * FROM hastalar ORDER BY id"

# @example kimlik error
psql -d asm -c "CREATE PUBLICATION anonim FOR TABLE hastalar (kan_grubu, il)"
psql -d asm -c "UPDATE hastalar SET kan_grubu = '0 Rh+' WHERE id = 2"

# @example uretilmis
psql -d asm -q -c "DROP PUBLICATION anonim"
psql -d asm -q <<'SQL'
CREATE TABLE olcumler (id int PRIMARY KEY, boy_cm int, kilo numeric,
  vki numeric GENERATED ALWAYS AS (round(kilo / (boy_cm / 100.0) ^ 2, 1)) STORED);
INSERT INTO olcumler (id, boy_cm, kilo) VALUES (1, 175, 82);
SQL
psql -d asm -c "CREATE PUBLICATION olcum_yayini FOR TABLE olcumler"
psql -p 5433 -d rapor -q -c "CREATE TABLE olcumler (id int PRIMARY KEY, boy_cm int, kilo numeric, vki numeric)"
psql -p 5433 -d rapor -q -c "CREATE SUBSCRIPTION olcum_abone CONNECTION 'port=5432 dbname=asm' PUBLICATION olcum_yayini" 2> /dev/null
until [ "$(psql -p 5433 -d rapor -Atc "SELECT count(*) FROM olcumler")" = "1" ]; do sleep 0.2; done
psql -d asm -c "ALTER PUBLICATION olcum_yayini SET (publish_generated_columns = stored)"
psql -d asm -c "INSERT INTO olcumler (id, boy_cm, kilo) VALUES (2, 162, 58)"
until [ "$(psql -p 5433 -d rapor -Atc "SELECT count(*) FROM olcumler")" = "2" ]; do sleep 0.2; done
psql -d asm -c "SELECT * FROM olcumler ORDER BY id"
psql -p 5433 -d rapor -c "SELECT * FROM olcumler ORDER BY id"

# 66.1 Database File Layout: where a table actually lives on disk.
# Belediye: a municipality's DBA traces a table to its files.

# @example kur
initdb -D /srv/belediye > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/belediye/postgresql.conf
pg_ctl -D /srv/belediye -l /srv/belediye.log -w start > /dev/null
psql -qc "CREATE DATABASE imar"
psql -d imar -qc "CREATE TABLE ruhsat (id int PRIMARY KEY, ada int, parsel int, aciklama text)" -c "INSERT INTO ruhsat SELECT g, g % 400, g % 90, 'ruhsat ' || g FROM generate_series(1, 100000) g" -c "VACUUM ruhsat"
echo kuruldu

# @example pgdata
#? Veri dizininin içi. Yapılandırma dosyaları da burada.
ls /srv/belediye

# @example veritabani
#? base altında her veritabanı için, veritabanının OID'iyle adlandırılmış bir dizin.
psql -Atc "SELECT datname || ' → base/' || oid FROM pg_database ORDER BY oid"
ls /srv/belediye/base

# @example tablo
#? Tablonun dosyası: pg_relation_filepath. OID ile relfilenode başta aynı.
psql -d imar -Atc "SELECT 'oid: ' || oid || ', relfilenode: ' || relfilenode FROM pg_class WHERE relname = 'ruhsat'"
yol=$(psql -d imar -Atc "SELECT pg_relation_filepath('ruhsat')")
echo "dosya: $yol"
#? Ana dosya, boş alan haritası (_fsm) ve görünürlük haritası (_vm).
ls /srv/belediye/$yol* | sed 's|.*/||'

# @example truncate
#? TRUNCATE yeni bir dosya oluşturur: OID aynı, relfilenode değişti.
psql -d imar -qc "TRUNCATE ruhsat"
psql -d imar -Atc "SELECT 'oid: ' || oid || ', relfilenode: ' || relfilenode || ', aynı mı: ' || (oid = relfilenode) FROM pg_class WHERE relname = 'ruhsat'"

# @example katalog
#? Bazı katalog tablolarında relfilenode 0: gerçek dosya için pg_relation_filenode.
psql -Atc "SELECT relname || ': relfilenode=' || relfilenode || ', pg_relation_filenode=' || pg_relation_filenode(oid) FROM pg_class WHERE relname = 'pg_class'" | sed -E 's/pg_relation_filenode=[0-9]+/pg_relation_filenode=N/'
psql -Atc "SELECT 'pg_database dosyası: ' || pg_relation_filepath('pg_database')"

# @example segment
#? 1 GB'ı aşan bir tablo segmentlere bölünür: dosya, dosya.1, ...
psql -d imar -qc "CREATE TABLE arsiv AS SELECT g AS id, repeat('x', 900) AS belge FROM generate_series(1, 1250000) g"
yol=$(psql -d imar -Atc "SELECT pg_relation_filepath('arsiv')")
ls /srv/belediye/$yol* | sed 's|.*/[0-9]*|<relfilenode>|'
psql -d imar -Atc "SELECT 'toplam: ' || pg_size_pretty(pg_relation_size('arsiv'))"

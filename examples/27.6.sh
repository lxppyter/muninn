# 27.6 Monitoring Disk Usage: a table with a TOAST table and indexes,
# relpages before and after VACUUM, the file on disk found with
# pg_relation_filepath, the catalog queries from the docs for TOAST and
# index sizes and the largest relations, the size functions, and oid2name.
# The cluster is new for each run, so OIDs and file names are stable.

# @example kur
initdb -D /srv/kuyum/veri > /dev/null 2>&1
pg_ctl -D /srv/kuyum/veri -l /srv/kuyum/veri.log start > /dev/null
psql -q -c "CREATE DATABASE kuyum"
psql -d kuyum -q -c "CREATE TABLE urunler (id int PRIMARY KEY, ad text, aciklama text)" -c "ALTER TABLE urunler ALTER COLUMN aciklama SET STORAGE EXTERNAL" -c "CREATE INDEX urunler_ad_idx ON urunler (ad)" -c "INSERT INTO urunler SELECT g, 'bilezik ' || g, repeat('altın ', 600) FROM generate_series(1, 5000) g"
psql -d kuyum -c "SELECT pg_relation_filepath(oid), relpages FROM pg_class WHERE relname = 'urunler'"
psql -d kuyum -q -c "VACUUM ANALYZE urunler"
psql -d kuyum -c "SELECT pg_relation_filepath(oid), relpages FROM pg_class WHERE relname = 'urunler'"

# @example dosya
cd /srv/kuyum/veri
DOSYA=$(psql -d kuyum -Atc "SELECT pg_relation_filepath('urunler')")
ls -l "$DOSYA" | awk '{print $5, $9}'
echo "$(( $(stat -c %s "$DOSYA") / 8192 )) sayfa"

# @example toast
psql -d kuyum -c "SELECT relname, relpages, pg_relation_size(oid) / 8192 AS dosyadaki_sayfa FROM pg_class, (SELECT reltoastrelid FROM pg_class WHERE relname = 'urunler') AS ss WHERE oid = ss.reltoastrelid OR oid = (SELECT indexrelid FROM pg_index WHERE indrelid = ss.reltoastrelid) ORDER BY relname"

# @example indeksler
psql -d kuyum -c "SELECT c2.relname, c2.relpages FROM pg_class c, pg_class c2, pg_index i WHERE c.relname = 'urunler' AND c.oid = i.indrelid AND c2.oid = i.indexrelid ORDER BY c2.relname"

# @example en-buyuk
psql -d kuyum -c "SELECT relname, relkind, relpages FROM pg_class ORDER BY relpages DESC LIMIT 5"

# @example fonksiyonlar
psql -d kuyum -c "SELECT pg_size_pretty(pg_relation_size('urunler')) AS ana_dosya, pg_size_pretty(pg_table_size('urunler')) AS tablo, pg_size_pretty(pg_indexes_size('urunler')) AS indeksler, pg_size_pretty(pg_total_relation_size('urunler')) AS toplam"
psql -d kuyum -c "SELECT pg_total_relation_size('urunler') = pg_table_size('urunler') + pg_indexes_size('urunler') AS toplam_tutuyor"
psql -d kuyum -c "SELECT datname, pg_size_pretty(pg_database_size(datname)) AS boyut FROM pg_database WHERE datname = 'kuyum'"

# @example oid2name
oid2name -d kuyum -t urunler

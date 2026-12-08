# 27.2.14 pg_stat_io: I/O per backend type, object and context. With
# shared_buffers = 16MB, a 3 MB table is read once and then found in shared
# buffers (context normal), a 57 MB sequential scan goes through a bulkread
# ring and is read from disk on every scan (reuses), and a large UPDATE makes
# the client backend evict and write dirty buffers itself. Counts include a
# few catalog reads, so they are printed as ratios to the table's page count.

# @example kur
initdb -D /srv/market/veri > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/market/veri/postgresql.conf
echo "autovacuum = off" >> /srv/market/veri/postgresql.conf
echo "shared_buffers = '16MB'" >> /srv/market/veri/postgresql.conf
echo "max_parallel_workers_per_gather = 0" >> /srv/market/veri/postgresql.conf
echo "track_io_timing = on" >> /srv/market/veri/postgresql.conf
pg_ctl -D /srv/market/veri -l /srv/market/veri.log start > /dev/null
psql -q -c "CREATE DATABASE market"
psql -d market -q -c "CREATE TABLE urunler (id int PRIMARY KEY, ad text, fiyat numeric)" -c "INSERT INTO urunler SELECT g, 'Ürün ' || g, 10 FROM generate_series(1, 50000) g" -c "CREATE TABLE satislar (id int, urun_id int, tutar numeric, aciklama text)" -c "INSERT INTO satislar SELECT g, g % 50000 + 1, 25, repeat('x', 100) FROM generate_series(1, 400000) g" -c "VACUUM ANALYZE"
pg_ctl -D /srv/market/veri restart -m fast -l /srv/market/veri.log > /dev/null
psql -d market -c "SELECT relname, pg_size_pretty(pg_relation_size(oid)) AS boyut, relpages FROM pg_class WHERE relname IN ('urunler', 'satislar') ORDER BY 1 DESC"

# @example kucuk
psql -q -c "SELECT pg_stat_reset_shared('io')" > /dev/null
psql -d market -c "SELECT count(*) FROM urunler" -c "SELECT count(*) FROM urunler" -c "SELECT count(*) FROM urunler" > /dev/null
psql -d market -c "SELECT context, reads AS okuma_islemi, round(read_bytes / 8192 / p, 1) AS okunan_sayfa, round(hits / p, 1) AS isabet FROM pg_stat_io, (SELECT relpages::numeric AS p FROM pg_class WHERE relname = 'urunler') s WHERE backend_type = 'client backend' AND object = 'relation' AND reads + hits > 0 ORDER BY 1"

# @example buyuk
psql -q -c "SELECT pg_stat_reset_shared('io')" > /dev/null
psql -d market -c "SELECT count(*) FROM satislar" -c "SELECT count(*) FROM satislar" > /dev/null
psql -d market -c "SELECT context, reads AS okuma_islemi, round(read_bytes / 8192 / p, 1) AS okunan_sayfa, round(hits / p, 1) AS isabet, round(reuses / p, 1) AS yeniden_kullanim FROM pg_stat_io, (SELECT relpages::numeric AS p FROM pg_class WHERE relname = 'satislar') s WHERE backend_type = 'client backend' AND object = 'relation' AND reads + hits > 0 ORDER BY 1"

# @example yazma
psql -q -c "SELECT pg_stat_reset_shared('io')" > /dev/null
psql -d market -c "UPDATE satislar SET tutar = tutar + 1"
psql -c "SELECT context, writes > 0 AS kendisi_yazdi, evictions > 0 AS tampon_bosaltti FROM pg_stat_io WHERE backend_type = 'client backend' AND object = 'relation' AND context = 'normal'"

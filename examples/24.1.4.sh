# 24.1.4 Updating the Visibility Map: a freshly loaded table has no
# all-visible pages, so an index-only scan still visits the heap (Heap Fetches);
# VACUUM sets the bits and heap fetches drop to zero; an UPDATE clears the bit
# of the pages it touches; the next VACUUM skips all-visible pages; VACUUM
# FREEZE marks pages all-frozen. pg_visibility shows the map.

# @example kur
initdb -D /srv/sayfa/veri > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/sayfa/veri/postgresql.conf
echo "autovacuum = off" >> /srv/sayfa/veri/postgresql.conf
pg_ctl -D /srv/sayfa/veri -l /srv/sayfa/veri.log start > /dev/null
psql -q -c "CREATE DATABASE sayfa"
psql -d sayfa -q -c "CREATE EXTENSION pg_visibility" -c "CREATE TABLE kitaplar (id int PRIMARY KEY, baslik text, stok int)" -c "INSERT INTO kitaplar SELECT g, 'Kitap ' || g, 5 FROM generate_series(1, 100000) g" -c "ANALYZE kitaplar"
psql -d sayfa -c "SELECT pg_relation_size('kitaplar') / 8192 AS sayfa, all_visible, all_frozen FROM pg_visibility_map_summary('kitaplar')"

# @example once
psql -d sayfa -c "SET enable_seqscan = off" -c "SET enable_bitmapscan = off" -c "EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF) SELECT id FROM kitaplar WHERE id <= 20000"
psql -d sayfa -c "SELECT all_visible, all_frozen FROM pg_visibility_map_summary('kitaplar')"
psql -d sayfa -c "SET enable_seqscan = off" -c "SET enable_bitmapscan = off" -c "EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF) SELECT id FROM kitaplar WHERE id <= 20000" | grep "Heap Fetches"

# @example vacuum
psql -d sayfa -c "VACUUM kitaplar" -c "SELECT all_visible, all_frozen FROM pg_visibility_map_summary('kitaplar')"
psql -d sayfa -c "SET enable_seqscan = off" -c "SET enable_bitmapscan = off" -c "EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF) SELECT id FROM kitaplar WHERE id <= 20000"

# @example guncelle
psql -d sayfa -c "UPDATE kitaplar SET stok = stok - 1 WHERE id <= 3000"
psql -d sayfa -c "SELECT all_visible, all_frozen FROM pg_visibility_map_summary('kitaplar')"
psql -d sayfa -c "SET enable_seqscan = off" -c "SET enable_bitmapscan = off" -c "EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF) SELECT id FROM kitaplar WHERE id <= 20000"

# @example atlama
psql -d sayfa -c "VACUUM (VERBOSE) kitaplar" 2>&1 | grep -m 1 -o 'pages: .*'
psql -d sayfa -c "SELECT all_visible, all_frozen FROM pg_visibility_map_summary('kitaplar')"

# @example freeze
psql -d sayfa -c "VACUUM (FREEZE, VERBOSE) kitaplar" 2>&1 | grep -m 1 -o 'pages: .*'
psql -d sayfa -c "SELECT all_visible, all_frozen FROM pg_visibility_map_summary('kitaplar')"

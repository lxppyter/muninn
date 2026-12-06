-- 12.9 Preferred Index Types for Text Search
-- Sayfa kitapçısı: 50,000 second-hand book listings. Each listing has a
-- description of about 40 words. GIN or GiST for the search column?

-- @example kurulum
SET max_parallel_workers_per_gather = 0;
CREATE TABLE ilanlar (
  id    bigint PRIMARY KEY,
  notu  text NOT NULL,
  arama tsvector GENERATED ALWAYS AS (to_tsvector('simple', notu)) STORED
);
INSERT INTO ilanlar (id, notu)
SELECT g,
       (ARRAY['temiz','yıpranmış','imzalı','ilk baskı','sayfaları sararmış'])[1 + g % 5] || ' ' ||
       (SELECT string_agg('k' || ((g::bigint * 7919 + i * 104729) % 20000), ' ')
        FROM generate_series(1, 40) AS i) ||
       CASE WHEN g % 1000 = 2 THEN ' nadir' ELSE '' END
FROM generate_series(1, 50000) AS g;
ANALYZE ilanlar;
SELECT id, left(notu, 60) AS notun_basi, length(arama) AS kelime_sayisi FROM ilanlar WHERE id = 2;

-- @example gin
CREATE INDEX ilan_gin ON ilanlar USING gin (arama);
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF, TIMING OFF, SUMMARY OFF)
SELECT id FROM ilanlar WHERE arama @@ to_tsquery('simple', 'nadir & imzalı');

-- @example gist
CREATE INDEX ilan_gist ON ilanlar USING gist (arama);
DROP INDEX ilan_gin;
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF, TIMING OFF, SUMMARY OFF)
SELECT id FROM ilanlar WHERE arama @@ to_tsquery('simple', 'nadir & imzalı');

-- @example ikisi
CREATE INDEX ilan_gin ON ilanlar USING gin (arama);
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF, TIMING OFF, SUMMARY OFF)
SELECT id FROM ilanlar WHERE arama @@ to_tsquery('simple', 'nadir & imzalı');

-- @example boyut
SELECT indexrelid::regclass AS indeks, pg_size_pretty(pg_relation_size(indexrelid)) AS boyut
FROM pg_index WHERE indrelid = 'ilanlar'::regclass AND NOT indisprimary
ORDER BY 1;

-- @example bekleyen
DROP INDEX ilan_gist;
CREATE EXTENSION pgstattuple;
INSERT INTO ilanlar (id, notu)
SELECT g, 'temiz roman k' || g FROM generate_series(50001, 51000) AS g;
SELECT pending_pages AS bekleyen_sayfa, pending_tuples AS bekleyen_satir
FROM pgstatginindex('ilan_gin');

-- @example vacuum
VACUUM ilanlar;

-- @example bekleyen-sonra
SELECT pending_pages AS bekleyen_sayfa, pending_tuples AS bekleyen_satir
FROM pgstatginindex('ilan_gin');

-- 14.2 Statistics Used by the Planner
-- Hızlı Kargo: 100,000 shipments with province (il) and district (ilce).
-- A district belongs to exactly one province, but the planner does not know.

-- @example kurulum
SET max_parallel_workers_per_gather = 0;
SET default_statistics_target = 1000;   -- ANALYZE reads every row: stable estimates
CREATE TABLE gonderiler (
  id      int PRIMARY KEY,
  il      text NOT NULL,
  ilce    text NOT NULL,
  agirlik numeric(6,2) NOT NULL,
  notu    text
);
INSERT INTO gonderiler
SELECT g,
       (ARRAY['İstanbul','Ankara','İzmir','Bursa','Antalya'])[1 + (g % 20) / 4],
       (ARRAY['Kadıköy','Beşiktaş','Üsküdar','Şişli',
              'Çankaya','Keçiören','Yenimahalle','Mamak',
              'Karşıyaka','Bornova','Buca','Konak',
              'Nilüfer','Osmangazi','Yıldırım','Gemlik',
              'Muratpaşa','Konyaaltı','Kepez','Alanya'])[1 + g % 20],
       round((1 + (g::bigint * 7919) % 3000 / 100.0), 2),
       CASE WHEN g % 4 = 0 THEN 'Kapıya bırakılabilir' END
FROM generate_series(1, 100000) AS g;
ANALYZE gonderiler;
SELECT il, ilce, count(*) FROM gonderiler WHERE il = 'İzmir' GROUP BY il, ilce ORDER BY ilce;

-- @example pg-class
SELECT relpages AS sayfa, reltuples::bigint AS satir
FROM pg_class WHERE relname = 'gonderiler';

-- @example pg-stats
SELECT attname AS kolon, null_frac, n_distinct,
       most_common_vals AS sik_degerler, most_common_freqs AS sikliklar
FROM pg_stats
WHERE tablename = 'gonderiler' AND attname IN ('il', 'notu')
ORDER BY attname;

-- @example histogram
SELECT attname AS kolon, n_distinct, (histogram_bounds::text::numeric[])[1:6] AS ilk_sinirlar,
       round(correlation::numeric, 3) AS korelasyon
FROM pg_stats
WHERE tablename = 'gonderiler' AND attname IN ('agirlik', 'id')
ORDER BY attname;

-- @example tek-kosul
EXPLAIN (ANALYZE, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT id FROM gonderiler WHERE ilce = 'Karşıyaka';

-- @example iki-kosul
EXPLAIN (ANALYZE, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT id FROM gonderiler WHERE il = 'İzmir' AND ilce = 'Karşıyaka';

-- @example gruplama
EXPLAIN (ANALYZE, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT il, ilce, count(*) FROM gonderiler GROUP BY il, ilce;

-- @example istatistik-olustur
CREATE STATISTICS gonderi_il_ilce (dependencies, ndistinct, mcv) ON il, ilce FROM gonderiler;
EXPLAIN (ANALYZE, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT id FROM gonderiler WHERE il = 'İzmir' AND ilce = 'Karşıyaka';

-- @example istatistik-analyze
ANALYZE gonderiler;
EXPLAIN (ANALYZE, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT id FROM gonderiler WHERE il = 'İzmir' AND ilce = 'Karşıyaka';

-- @example gruplama-sonra
EXPLAIN (ANALYZE, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT il, ilce, count(*) FROM gonderiler GROUP BY il, ilce;

-- @example imkansiz
EXPLAIN (ANALYZE, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT id FROM gonderiler WHERE il = 'Ankara' AND ilce = 'Karşıyaka';

-- @example pg-stats-ext
SELECT statistics_name AS istatistik, dependencies AS bagimliliklar, n_distinct
FROM pg_stats_ext WHERE tablename = 'gonderiler';

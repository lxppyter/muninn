-- 15.2 When Can Parallel Query Be Used?
-- Hızlı Kargo: 2,000,000 shipments. The same aggregation is written in
-- several ways; only some of them get a parallel plan.

-- @example kurulum
CREATE TABLE gonderiler (
  id      bigint PRIMARY KEY,
  il      text NOT NULL,
  durum   text NOT NULL,
  agirlik numeric(6,2) NOT NULL
);
INSERT INTO gonderiler
SELECT g, (ARRAY['İstanbul','Ankara','İzmir','Bursa','Antalya'])[1 + g % 5],
       CASE WHEN g % 50 = 0 THEN 'yolda' ELSE 'teslim' END,
       round(((g::bigint * 7919) % 3000) / 100.0 + 1, 2)
FROM generate_series(1, 2000000) AS g;
CREATE TABLE il_ozet (il text, adet bigint, toplam_kg numeric);
ANALYZE gonderiler;
SELECT pg_size_pretty(pg_table_size('gonderiler')) AS tablo;

-- @example select
EXPLAIN (COSTS OFF)
SELECT il, count(*), sum(agirlik) FROM gonderiler GROUP BY il;

-- @example ctas
EXPLAIN (COSTS OFF)
CREATE TABLE il_ozet2 AS
SELECT il, count(*) AS adet, sum(agirlik) AS toplam_kg FROM gonderiler GROUP BY il;

-- @example insert-select
EXPLAIN (COSTS OFF)
INSERT INTO il_ozet
SELECT il, count(*), sum(agirlik) FROM gonderiler GROUP BY il;

-- @example for-update
EXPLAIN (COSTS OFF)
SELECT id FROM gonderiler WHERE durum = 'yolda' AND agirlik > 29 FOR UPDATE;

-- @example ayni-select
EXPLAIN (COSTS OFF)
SELECT id FROM gonderiler WHERE durum = 'yolda' AND agirlik > 29;

-- @example imlec
EXPLAIN (COSTS OFF)
DECLARE c CURSOR FOR SELECT il, count(*) FROM gonderiler GROUP BY il;

-- 11.3 Multicolumn Indexes
-- Martı Otel chain: 20 hotels, 200 000 reservations. Reception asks for one
-- hotel's arrivals on a day or in a week; column order in the index matters.

-- @example kurulum
SET max_parallel_workers_per_gather = 0;
CREATE TABLE rezervasyonlar (
  id         bigint PRIMARY KEY,
  otel_id    int NOT NULL,
  misafir_id int NOT NULL,
  giris      date NOT NULL
);
INSERT INTO rezervasyonlar
SELECT g, g % 20 + 1, (g::bigint * 7919) % 50000 + 1,
       date '2025-01-01' + (g / 200)
FROM generate_series(1, 200000) AS g;
ANALYZE rezervasyonlar;
SELECT count(*), count(DISTINCT otel_id) AS otel, min(giris), max(giris) FROM rezervasyonlar;

-- @example iki-kolon
CREATE INDEX rez_otel_giris ON rezervasyonlar (otel_id, giris);
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT id FROM rezervasyonlar
WHERE otel_id = 5 AND giris BETWEEN '2026-03-02' AND '2026-03-08';

-- @example ilk-kolon
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT count(*) FROM rezervasyonlar WHERE otel_id = 5;

-- @example ikinci-kolon
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT id FROM rezervasyonlar WHERE giris = '2026-03-02';

-- @example cok-degerli
CREATE INDEX rez_misafir_giris ON rezervasyonlar (misafir_id, giris);
DROP INDEX rez_otel_giris;
EXPLAIN (COSTS OFF)
SELECT id FROM rezervasyonlar WHERE giris = '2026-03-02';

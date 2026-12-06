-- 11.8 Partial Indexes
-- Bildirim servisi (notification service): SMS and e-mail jobs wait in a
-- queue table. Almost every job is finished; workers only look for waiting
-- ones. A new scenario for chapter 11.

-- @example kurulum
SET max_parallel_workers_per_gather = 0;
SET TIME ZONE 'Europe/Istanbul';
CREATE TABLE bildirimler (
  id        bigint PRIMARY KEY,
  kanal     text NOT NULL,          -- sms, eposta
  durum     text NOT NULL,          -- bekliyor, gonderildi, hata
  olusturma timestamptz NOT NULL
);
INSERT INTO bildirimler
SELECT g,
       CASE WHEN g % 3 = 0 THEN 'sms' ELSE 'eposta' END,
       CASE WHEN g % 200 = 0 THEN 'bekliyor'
            WHEN g % 500 = 1 THEN 'hata'
            ELSE 'gonderildi' END,
       timestamptz '2026-01-01 00:00+03' + g * interval '30 seconds'
FROM generate_series(1, 500000) AS g;
ANALYZE bildirimler;
SELECT durum, count(*) FROM bildirimler GROUP BY durum ORDER BY count(*) DESC;

-- @example tam-indeks
CREATE INDEX bildirim_durum_tam ON bildirimler (durum, olusturma);
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT id, kanal FROM bildirimler
WHERE durum = 'bekliyor'
ORDER BY olusturma
LIMIT 10;

-- @example kismi-indeks
CREATE INDEX bildirim_bekleyen ON bildirimler (olusturma) WHERE durum = 'bekliyor';
DROP INDEX bildirim_durum_tam;
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT id, kanal FROM bildirimler
WHERE durum = 'bekliyor'
ORDER BY olusturma
LIMIT 10;

-- @example boyut
CREATE INDEX bildirim_durum_tam ON bildirimler (durum, olusturma);
SELECT indexrelid::regclass AS indeks,
       pg_size_pretty(pg_relation_size(indexrelid)) AS boyut,
       pg_get_expr(indpred, indrelid) AS kosul
FROM pg_index
WHERE indrelid = 'bildirimler'::regclass AND indexrelid::regclass::text <> 'bildirimler_pkey'
ORDER BY pg_relation_size(indexrelid) DESC;

-- @example kosul-uyusmaz
DROP INDEX bildirim_durum_tam;
EXPLAIN (COSTS OFF)
SELECT id FROM bildirimler WHERE durum <> 'gonderildi' ORDER BY olusturma LIMIT 10;

-- @example kosul-dar
EXPLAIN (COSTS OFF)
SELECT id FROM bildirimler
WHERE durum = 'bekliyor' AND kanal = 'sms'
ORDER BY olusturma LIMIT 10;

-- @example parametre
PREPARE siradaki(text) AS
  SELECT id FROM bildirimler WHERE durum = $1 ORDER BY olusturma LIMIT 10;
SET plan_cache_mode = force_generic_plan;
EXPLAIN (COSTS OFF) EXECUTE siradaki('bekliyor');
RESET plan_cache_mode;
DEALLOCATE siradaki;

-- @example parametre-ozel
PREPARE siradaki(text) AS
  SELECT id FROM bildirimler WHERE durum = $1 ORDER BY olusturma LIMIT 10;
SET plan_cache_mode = force_custom_plan;
EXPLAIN (COSTS OFF) EXECUTE siradaki('bekliyor');
RESET plan_cache_mode;
DEALLOCATE siradaki;

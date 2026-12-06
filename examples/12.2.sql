-- 12.2 Tables and Indexes (Full Text Search)
-- Martı Otel: 100,000 guest reviews. The reception searches them by words,
-- e.g. reviews that say the spa was closed.

-- @example kurulum
SET max_parallel_workers_per_gather = 0;
CREATE TABLE yorumlar (
  id     bigint PRIMARY KEY,
  baslik text,
  metin  text NOT NULL
);
INSERT INTO yorumlar
SELECT g,
       CASE WHEN g % 7 = 0 THEN NULL
            ELSE (ARRAY['Güzel tatil','Fena değil','Yine geliriz','Beklediğimiz gibi değil'])[1 + g % 4] END,
       (ARRAY['Oda temiz ve ferahtı.','Oda küçüktü ama temizdi.','Oda biraz eski.'])[1 + g % 3] || ' ' ||
       (ARRAY['Kahvaltı çok zengindi.','Kahvaltı sıradandı.','Kahvaltıda simit vardı.'])[1 + (g / 3) % 3] || ' ' ||
       (ARRAY['Havuz kalabalıktı.','Plaj çok yakın.','Personel güler yüzlü.','Otopark yoktu.'])[1 + (g / 9) % 4] ||
       CASE WHEN g % 2000 = 0 THEN ' Spa merkezi kapalıydı.' ELSE '' END
FROM generate_series(1, 100000) AS g;
ANALYZE yorumlar;
SELECT id, baslik, metin FROM yorumlar WHERE id IN (1, 2000) ORDER BY id;

-- @example indekssiz
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT id FROM yorumlar
WHERE to_tsvector('simple', metin) @@ to_tsquery('simple', 'spa & kapalı:*');

-- @example ifade-indeksi
CREATE INDEX yorum_metin_fts ON yorumlar USING gin (to_tsvector('simple', metin));
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT id FROM yorumlar
WHERE to_tsvector('simple', metin) @@ to_tsquery('simple', 'spa & kapalı:*');

-- @example tek-parametre error
CREATE INDEX yorum_metin_fts2 ON yorumlar USING gin (to_tsvector(metin));

-- @example farkli-yapilandirma
EXPLAIN (COSTS OFF)
SELECT id FROM yorumlar
WHERE to_tsvector('turkish', metin) @@ to_tsquery('turkish', 'spa');

-- @example null-birlesim
SELECT baslik, baslik || ' ' || metin AS birlesik,
       to_tsvector('simple', baslik || ' ' || metin) AS belge
FROM yorumlar WHERE id = 14000;
SELECT count(*) AS bulunamayan FROM yorumlar
WHERE to_tsvector('simple', baslik || ' ' || metin) IS NULL;

-- @example uretilen-kolon
ALTER TABLE yorumlar ADD COLUMN arama tsvector
  GENERATED ALWAYS AS (to_tsvector('simple', coalesce(baslik, '') || ' ' || metin)) STORED;
CREATE INDEX yorum_arama ON yorumlar USING gin (arama);
SELECT id, baslik, arama FROM yorumlar WHERE id = 14000;

-- @example uretilen-sorgu
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT id FROM yorumlar
WHERE arama @@ websearch_to_tsquery('simple', 'spa kapalıydı');

-- @example boyut
SELECT 'tablo' AS ne, pg_size_pretty(pg_table_size('yorumlar')) AS boyut
UNION ALL
SELECT indexrelid::regclass::text, pg_size_pretty(pg_relation_size(indexrelid))
FROM pg_index WHERE indrelid = 'yorumlar'::regclass AND NOT indisprimary;

-- 8.15 Arrays
-- Martı Otel: each room lists its amenities. The list is short, read with
-- the room, and searched by "rooms with a balcony".

-- @example kurulum
CREATE TABLE oda (
    oda_no     integer PRIMARY KEY,
    olanaklar  text[] NOT NULL DEFAULT '{}'
);
INSERT INTO oda VALUES
    (101, ARRAY['balkon', 'deniz', 'jakuzi']),
    (102, '{balkon, minibar}'),
    (103, '{}');
SELECT oda_no, olanaklar, cardinality(olanaklar) AS adet
FROM oda ORDER BY oda_no;

-- @example eleman
SELECT olanaklar[1] AS ilk,
       olanaklar[0] AS sifirinci,
       olanaklar[2:3] AS dilim
FROM oda WHERE oda_no = 101;

-- @example arama
SELECT oda_no FROM oda
WHERE olanaklar @> ARRAY['balkon']
ORDER BY oda_no;

-- @example any
SELECT oda_no FROM oda
WHERE 'jakuzi' = ANY (olanaklar);

-- @example unnest
SELECT olanak, count(*) AS oda_sayisi
FROM oda, unnest(olanaklar) AS olanak
GROUP BY olanak
ORDER BY oda_sayisi DESC, olanak;

-- @example ekle
UPDATE oda SET olanaklar = array_append(olanaklar, 'minibar')
WHERE oda_no = 101;
SELECT olanaklar FROM oda WHERE oda_no = 101;

-- @example indeks
CREATE INDEX oda_olanaklar_gin ON oda USING gin (olanaklar);
SET enable_seqscan = off;
EXPLAIN (COSTS OFF)
SELECT oda_no FROM oda WHERE olanaklar @> ARRAY['balkon'];
RESET enable_seqscan;

-- @example boyut
SELECT oda_no, cardinality(olanaklar) AS adet, pg_column_size(olanaklar) AS bayt
FROM oda ORDER BY oda_no;

-- 10.1 Type Conversion: Overview
-- Hızlı Kargo: tracking codes and postal codes are text, ids are bigint.
-- Some queries mix the types; PostgreSQL either converts or refuses.

-- @example kurulum
CREATE TABLE gonderiler (
  id         bigint PRIMARY KEY,
  takip      text NOT NULL,
  posta_kodu text NOT NULL,
  kg         numeric(6,2) NOT NULL
);
INSERT INTO gonderiler
SELECT g, 'HK-' || g, lpad((g % 81 + 1)::text, 2, '0') || '100', (g % 30) + 0.5
FROM generate_series(1, 10000) AS g;
ANALYZE gonderiler;
SELECT * FROM gonderiler WHERE id IN (5, 4242) ORDER BY id;

-- @example tip-hata error
SELECT takip + 1 FROM gonderiler WHERE id = 5;

-- @example bilinmeyen
SELECT pg_typeof('42')     AS tirnakli_sabit,
       '42' + 1             AS toplam,
       pg_typeof('42' + 1)  AS toplamin_tipi,
       kg + '0.5'           AS kg_arti
FROM gonderiler WHERE id = 5;

-- @example bilinmeyen-hata error
SELECT '1' + '2';

-- @example acik
SELECT CAST('42' AS integer)       AS cast_ile,
       '42'::integer               AS iki_nokta,
       integer '42'                AS tip_once,
       '2026-12-07'::date + 1      AS yarin,
       posta_kodu::integer         AS posta_sayi
FROM gonderiler WHERE id = 5;

-- @example ortuk
SELECT pg_typeof(2 + 3::bigint)          AS int_arti_bigint,
       pg_typeof(2 + 1.5)                AS int_arti_numeric,
       pg_typeof(1.5 + 2.5::float8)      AS numeric_arti_float,
       pg_typeof(now() + interval '1 day') AS zaman_arti_aralik;

-- @example indeks-dogru
EXPLAIN (COSTS OFF) SELECT * FROM gonderiler WHERE id = 4242;

-- @example indeks-yanlis
EXPLAIN (COSTS OFF) SELECT * FROM gonderiler WHERE id = 4242.0;

-- @example indeks-metin
EXPLAIN (COSTS OFF) SELECT * FROM gonderiler WHERE id = '4242';

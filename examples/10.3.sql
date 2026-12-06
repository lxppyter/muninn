-- 10.3 Type Conversion: Functions
-- Martı Otel: occupancy ratios, room numbers as text, and a discount
-- function that someone later overloads.

-- @example kurulum
CREATE TABLE odalar (no int PRIMARY KEY, kat int NOT NULL, dolu_gece int NOT NULL);
INSERT INTO odalar VALUES (101, 1, 21), (102, 1, 30), (205, 2, 9), (312, 3, 17);
SELECT * FROM odalar ORDER BY no;

-- @example secim
SELECT pg_typeof(round(42))       AS round_int,
       pg_typeof(round(4.5))      AS round_numeric,
       pg_typeof(round(4.5::float8)) AS round_float;

-- @example round-hata error
SELECT no, round(dolu_gece / 30.0::float8 * 100, 1) AS doluluk
FROM odalar;

-- @example round-dogru
SELECT no, round(dolu_gece / 30.0 * 100, 1)                AS numeric_ile,
           round((dolu_gece / 30.0::float8 * 100)::numeric, 1) AS cevirerek
FROM odalar
ORDER BY no;

-- @example metin-hata error
SELECT no, left(no, 1) AS kat_hanesi FROM odalar;

-- @example metin-dogru
SELECT no, left(no::text, 1) AS kat_hanesi, length(no::text) AS hane
FROM odalar
ORDER BY no;

-- @example any
SELECT concat('Oda ', no, ' · ', dolu_gece, ' gece') AS etiket
FROM odalar
ORDER BY no;

-- @example asiri-yukleme
CREATE FUNCTION indirimli(fiyat numeric) RETURNS numeric
  LANGUAGE sql RETURN round(fiyat * 0.9, 2);
SELECT indirimli(1500) AS int_ile, indirimli(1500.50) AS numeric_ile, indirimli('1500') AS metin_ile;

-- @example ikinci-surum
CREATE FUNCTION indirimli(fiyat bigint) RETURNS bigint
  LANGUAGE sql RETURN fiyat * 9 / 10;
SELECT indirimli(1500.50) AS numeric_ile, indirimli(1500::bigint) AS bigint_ile;

-- @example eski-cagri error
SELECT indirimli(1500);


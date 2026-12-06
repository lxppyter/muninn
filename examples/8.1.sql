-- 8.1 Numeric Types
-- Cüzdan: counters, ids, money and measurements. Each needs a different
-- numeric type.

-- @example kurulum
CREATE TABLE sayilar (
    s  smallint,
    i  integer,
    b  bigint,
    n  numeric(12,2),
    d  double precision
);
INSERT INTO sayilar VALUES (14500, 14500, 14500, 14500.00, 14500);

-- ===== Integers =====

-- @example boyut
SELECT pg_column_size(s) AS "smallint",
       pg_column_size(i) AS "integer",
       pg_column_size(b) AS "bigint",
       pg_column_size(n) AS "numeric",
       pg_column_size(d) AS "double"
FROM sayilar;

-- @example tasma error
SELECT 2147483647 + 1;

-- @example bigint
SELECT 2147483647::bigint + 1;

-- @example tam-bolme
SELECT 7 / 2 AS integer_bolme, 7 / 2.0 AS numeric_bolme, 7 % 2 AS kalan;

-- ===== numeric =====

-- @example olcek
SELECT 12.345::numeric(12,2) AS yuvarlandi, 12.344::numeric(12,2) AS asagi;

-- @example kesinlik-hata error
SELECT 12345678901.00::numeric(12,2);

-- @example float-toplam
SELECT sum(0.1::double precision) AS double_toplam,
       sum(0.1::numeric)          AS numeric_toplam
FROM generate_series(1, 10);

-- @example round
SELECT round(2.5::numeric)          AS numeric_2_5,
       round(2.5::double precision) AS double_2_5,
       round(3.5::double precision) AS double_3_5;

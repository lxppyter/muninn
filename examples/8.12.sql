-- 8.12 UUID Type
-- Hızlı Kargo: customers track parcels with a public tracking number.
-- A sequential number would let anyone guess other people's parcels.

-- @example kurulum
CREATE TABLE gonderi (
    takip_no  uuid PRIMARY KEY DEFAULT uuidv7(),
    alici     text NOT NULL
);
INSERT INTO gonderi (alici) VALUES ('Ayşe'), ('Mehmet'), ('Zeynep');
SELECT takip_no, alici FROM gonderi;

-- @example yazim
SELECT 'A0EEBC999C0B4EF8BB6D6BB9BD380A11'::uuid AS tiresiz_buyuk_harf;

-- @example gecersiz error
SELECT 'HK-2026-000123'::uuid;

-- @example surum
SELECT uuid_extract_version(uuidv4()) AS v4,
       uuid_extract_version(uuidv7()) AS v7,
       uuid_extract_timestamp(uuidv7()) IS NOT NULL AS v7_zaman_tasir;

-- @example siralama
WITH v AS (
    SELECT n, uuidv4() AS rastgele, uuidv7() AS zamanli
    FROM generate_series(1, 1000) AS n
)
SELECT bool_and(rastgele < sonraki_rastgele) AS v4_sirali,
       bool_and(zamanli < sonraki_zamanli)   AS v7_sirali
FROM (
    SELECT rastgele, lead(rastgele) OVER (ORDER BY n) AS sonraki_rastgele,
           zamanli,  lead(zamanli)  OVER (ORDER BY n) AS sonraki_zamanli
    FROM v
) s
WHERE sonraki_zamanli IS NOT NULL;

-- @example boyut
CREATE TABLE gonderi_metin AS SELECT takip_no::text AS takip_no FROM gonderi;
SELECT (SELECT pg_column_size(takip_no) FROM gonderi LIMIT 1)       AS uuid_bayt,
       (SELECT pg_column_size(takip_no) FROM gonderi_metin LIMIT 1) AS metin_bayt,
       pg_column_size(1::bigint)                                    AS bigint_bayt;

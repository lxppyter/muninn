-- 8.0 Overview: Choosing a Type
-- Martı Otel: the same reservations stored twice, once with every column
-- as text and once with proper types. The type decides what is accepted,
-- how values sort, what can be computed and how much space they take.

-- @example kurulum
CREATE TABLE rezervasyon_metin (
    rez_no  text,
    giris   text,
    gece    text,
    tutar   text
);
CREATE TABLE rezervasyon (
    rez_no  integer PRIMARY KEY,
    giris   date NOT NULL,
    gece    integer NOT NULL,
    tutar   numeric(10,2) NOT NULL
);
INSERT INTO rezervasyon_metin VALUES
    ('1', '2026-12-20', '2',  '3000.00'),
    ('2', '2026-12-22', '10', '14500.00'),
    ('3', '2026-12-24', '7',  '9800.00');
INSERT INTO rezervasyon VALUES
    (1, '2026-12-20', 2,  3000.00),
    (2, '2026-12-22', 10, 14500.00),
    (3, '2026-12-24', 7,  9800.00);

-- ===== The type checks the value =====

-- @example metin-kabul
INSERT INTO rezervasyon_metin VALUES ('4', '2026-02-30', 'üç', '1.200,50');

-- @example tip-red error
INSERT INTO rezervasyon VALUES (4, '2026-02-30', 3, 1200.50);

-- ===== The type decides the order =====

-- @example metin-siralama
SELECT rez_no, gece FROM rezervasyon_metin WHERE rez_no <> '4' ORDER BY gece;

-- @example tip-siralama
SELECT rez_no, gece FROM rezervasyon ORDER BY gece;

-- ===== The type brings its operations =====

-- @example tip-hesap
SELECT rez_no, giris, giris + gece AS cikis, round(tutar / gece, 2) AS gecelik
FROM rezervasyon ORDER BY rez_no;

-- @example metin-hesap error
SELECT giris + gece AS cikis FROM rezervasyon_metin;

-- @example float-para
SELECT 0.1::float8 + 0.2::float8 = 0.3 AS float_ile,
       0.1::numeric + 0.2::numeric = 0.3 AS numeric_ile;

-- ===== The type decides the size =====

-- @example boyut
SELECT pg_column_size(m.giris) AS giris_text,
       pg_column_size(r.giris) AS giris_date,
       pg_column_size(m.tutar) AS tutar_text,
       pg_column_size(r.tutar) AS tutar_numeric
FROM rezervasyon r
JOIN rezervasyon_metin m ON m.rez_no = r.rez_no::text
WHERE r.rez_no = 2;

-- ===== Looking up a column's type =====

-- @example kolon-tipleri
SELECT column_name, data_type, numeric_precision, numeric_scale
FROM information_schema.columns
WHERE table_name = 'rezervasyon'
ORDER BY ordinal_position;

-- 8.3 Character Types
-- Patili Veteriner: pet names with a length limit, a fixed-width species
-- code and free notes. text, varchar(n) and char(n) behave differently.

-- @example kurulum
CREATE TABLE hayvan (
    hayvan_id  integer PRIMARY KEY,
    ad         varchar(10) NOT NULL,
    tur        char(5) NOT NULL,
    notlar     text
);
INSERT INTO hayvan VALUES
    (1, 'Pamuk', 'kedi',  'Aşıları tam.'),
    (2, 'Duman', 'köpek', NULL);

-- ===== varchar(n) =====

-- @example uzun-hata error
INSERT INTO hayvan VALUES (3, 'Prenses Pamuk', 'kedi', NULL);

-- @example fazla-bosluk
INSERT INTO hayvan VALUES (3, 'Fındık      ', 'kuş', NULL)
RETURNING ad, length(ad);

-- @example cast-kirpma
SELECT 'Prenses Pamuk'::varchar(10) AS kirpildi;

-- @example karakter-bayt
SELECT ad, length(ad) AS karakter, octet_length(ad) AS bayt
FROM hayvan WHERE hayvan_id = 3;

-- ===== char(n) =====

-- @example char-dolgu
SELECT tur, length(tur) AS uzunluk, octet_length(tur) AS bayt, '[' || tur || ']' AS birlestir
FROM hayvan ORDER BY hayvan_id;

-- @example char-karsilastirma
SELECT 'kedi'::char(5) = 'kedi   '::char(5) AS char_ile,
       'kedi'::text    = 'kedi   '::text    AS text_ile;

-- ===== Storage =====

-- @example boyut
SELECT ad, pg_column_size(ad) AS ad_bayt, tur, pg_column_size(tur) AS tur_bayt
FROM hayvan ORDER BY hayvan_id;

-- @example name-tipi
SELECT pg_column_size('pamuk'::name) AS name_bayt,
       length(repeat('a', 70)::name) AS kirpilan_uzunluk;

-- 9.7 Pattern Matching
-- Sayfa kitapçısı: searching titles, finding campaign labels that contain a
-- literal %, and checking ISBNs typed by hand.

-- @example kurulum
CREATE TABLE kitap (
    kitap_no  integer PRIMARY KEY,
    baslik    text NOT NULL,
    isbn      text NOT NULL,
    etiket    text
);
INSERT INTO kitap VALUES
    (1, 'Suç ve Ceza (1866)',       '978-975-07-0123-4', '%20 indirim'),
    (2, 'Sefiller (1862)',          '9789750719387',     'yeni baskı'),
    (3, 'Kürk Mantolu Madonna (1943)', '978-975-08-SAYFA',  NULL),
    (4, 'Tutunamayanlar (1972)',    '978 975 470 0123',  '%50 indirim');

-- @example like
SELECT baslik,
       baslik LIKE 'S%'       AS s_ile_baslar,
       baslik LIKE '%ceza%'   AS like_ceza,
       baslik ILIKE '%ceza%'  AS ilike_ceza
FROM kitap
ORDER BY kitap_no;

-- @example kacis
SELECT etiket,
       etiket LIKE '%\%%'   AS yuzde_iceriyor,
       etiket LIKE '\%5_ %' AS yuzde_5x
FROM kitap
WHERE etiket IS NOT NULL
ORDER BY kitap_no;

-- @example regex-dogrula
SELECT isbn,
       regexp_replace(isbn, '[^0-9]', '', 'g')                     AS rakamlar,
       regexp_replace(isbn, '[^0-9]', '', 'g') ~ '^97[89][0-9]{10}$' AS gecerli
FROM kitap
ORDER BY kitap_no;

-- @example regex-cikar
SELECT (regexp_match(baslik, '\((\d{4})\)'))[1]::integer AS yil,
       trim(regexp_replace(baslik, '\(\d{4}\)', ''))     AS sade_baslik
FROM kitap
ORDER BY yil;

-- @example indeks
CREATE INDEX kitap_baslik_desen ON kitap (baslik text_pattern_ops);
SET enable_seqscan = off;
EXPLAIN (COSTS OFF) SELECT baslik FROM kitap WHERE baslik LIKE 'Suç%';
EXPLAIN (COSTS OFF) SELECT baslik FROM kitap WHERE baslik LIKE '%Ceza%';
RESET enable_seqscan;

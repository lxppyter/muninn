-- 7.3 Select Lists
-- Cüzdan: the same transaction table, shown in different shapes: some
-- columns, computed columns with readable names, and distinct values.

-- @example kurulum
CREATE TABLE musteri (
    musteri_id  integer PRIMARY KEY,
    ad          text NOT NULL
);
CREATE TABLE islem (
    islem_id    integer PRIMARY KEY,
    musteri_id  integer NOT NULL REFERENCES musteri,
    tur         text NOT NULL,
    kanal       text,
    tutar       numeric(10,2) NOT NULL,
    tarih       date NOT NULL
);
INSERT INTO musteri VALUES (1, 'Aslı'), (2, 'Barış'), (3, 'Ceren');
INSERT INTO islem VALUES
    (1, 1, 'yatırma', 'mobil', 500.00, '2026-12-01'),
    (2, 1, 'çekme',   'şube',  120.00, '2026-12-03'),
    (3, 2, 'yatırma', 'mobil', 900.00, '2026-12-02'),
    (4, 2, 'yatırma', NULL,    300.00, '2026-12-05'),
    (5, 3, 'çekme',   NULL,     60.00, '2026-12-04'),
    (6, 1, 'yatırma', 'mobil', 250.00, '2026-12-06');

-- ===== Items =====

-- @example tablo-yildiz
SELECT m.*, i.tutar
FROM musteri m JOIN islem i ON i.musteri_id = m.musteri_id
WHERE i.tarih = '2026-12-01';

-- @example belirsiz-hata error
SELECT musteri_id, tutar
FROM musteri m JOIN islem i ON i.musteri_id = m.musteri_id;

-- @example nitelikli
SELECT m.musteri_id, m.ad, i.tutar
FROM musteri m JOIN islem i ON i.musteri_id = m.musteri_id
WHERE i.tarih = '2026-12-01';

-- ===== Column labels =====

-- @example adsiz
SELECT tutar * 0.01, upper(tur), tutar
FROM islem WHERE islem_id = 1;

-- @example etiket
SELECT tutar * 0.01 AS komisyon, upper(tur) AS islem_turu
FROM islem WHERE islem_id = 1;

-- @example as-siz
SELECT tutar * 0.01 komisyon FROM islem WHERE islem_id = 1;

-- @example anahtar-hata error
SELECT tutar order FROM islem;

-- @example anahtar-as
SELECT tutar AS order, tarih AS from FROM islem WHERE islem_id = 1;

-- @example tirnak
SELECT tutar AS "Tutar (TL)", tarih AS "İşlem Tarihi" FROM islem WHERE islem_id = 1;

-- ===== DISTINCT =====

-- @example distinct
SELECT DISTINCT tur FROM islem ORDER BY tur;

-- @example distinct-coklu
SELECT DISTINCT musteri_id, tur FROM islem ORDER BY musteri_id, tur;

-- @example distinct-null
SELECT DISTINCT kanal FROM islem ORDER BY kanal;

-- @example distinct-on
SELECT DISTINCT ON (musteri_id) musteri_id, tarih, tutar
FROM islem
ORDER BY musteri_id, tarih DESC;

-- @example distinct-on-hata error
SELECT DISTINCT ON (musteri_id) musteri_id, tarih, tutar
FROM islem
ORDER BY tarih DESC;

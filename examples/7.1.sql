-- 7.1 Overview
-- Sayfa kitapçısı: the first questions anyone asks the database. Every one
-- of them is a SELECT.

-- @example kurulum
CREATE TABLE kitap (
    isbn   text PRIMARY KEY,
    ad     text NOT NULL,
    yazar  text NOT NULL,
    fiyat  numeric(8,2) NOT NULL,
    stok   integer NOT NULL
);
INSERT INTO kitap VALUES
    ('978-1', 'Kürk Mantolu Madonna', 'Sabahattin Ali', 180.00, 12),
    ('978-2', 'İçimizdeki Şeytan', 'Sabahattin Ali', 210.00, 4),
    ('978-3', 'Tutunamayanlar', 'Oğuz Atay', 420.00, 3),
    ('978-4', 'Tehlikeli Oyunlar', 'Oğuz Atay', 390.00, 2),
    ('978-5', 'İnce Memed', 'Yaşar Kemal', 260.00, 7),
    ('978-6', 'Yer Demir Gök Bakır', 'Yaşar Kemal', 240.00, 1),
    ('978-7', 'Saatleri Ayarlama Enstitüsü', 'Ahmet Hamdi Tanpınar', 450.00, 6),
    ('978-8', 'Huzur', 'Ahmet Hamdi Tanpınar', 280.00, 1);

-- @example yildiz
SELECT * FROM kitap;

-- @example kolonlar
SELECT ad, fiyat * stok AS stok_degeri FROM kitap;

-- @example hesap
SELECT 3 * 4;

-- @example fonksiyon
SELECT upper('sayfa') AS buyuk, length('Kürk Mantolu Madonna') AS harf, round(pi()::numeric, 4) AS pi;

-- @example rastgele
SELECT setseed(0.42);
SELECT random() < 1 AS hep_dogru, random() = random() AS ayni_mi;

-- @example takma-ad-hata error
SELECT ad, fiyat * stok AS stok_degeri
FROM kitap
WHERE stok_degeri > 1000;

-- @example takma-ad-order
SELECT ad, fiyat * stok AS stok_degeri
FROM kitap
WHERE fiyat * stok > 1000
ORDER BY stok_degeri DESC;

-- @example tam
SELECT yazar, sum(stok) AS toplam_stok
FROM kitap
WHERE fiyat < 400
GROUP BY yazar
HAVING sum(stok) > 1
ORDER BY toplam_stok DESC
LIMIT 2;

-- 7.5 Sorting Rows (ORDER BY)
-- Hızlı Kargo: the same shipments, listed for different desks: heaviest
-- first, waiting ones first, cities in Turkish alphabetical order.

-- @example kurulum
CREATE TABLE gonderi (
    gonderi_no     integer PRIMARY KEY,
    sehir          text NOT NULL,
    agirlik_kg     numeric(5,1) NOT NULL,
    teslim_tarihi  date,
    ucret          numeric(8,2) NOT NULL
);
INSERT INTO gonderi VALUES
    (101, 'İzmir',     2.5, '2026-12-03',  80.00),
    (102, 'Ankara',   12.0, NULL,         150.00),
    (103, 'Bursa',     2.5, '2026-12-01',  60.00),
    (104, 'Adana',     0.8, '2026-12-04',  45.00),
    (105, 'Ankara',    5.0, '2026-12-02',  90.00),
    (106, 'Çorum',     3.0, NULL,          70.00),
    (107, 'Zonguldak', 1.2, '2026-12-05',  55.00);

-- ===== ASC, DESC, several keys =====

-- @example artan
SELECT gonderi_no, agirlik_kg FROM gonderi ORDER BY agirlik_kg;

-- @example azalan
SELECT gonderi_no, agirlik_kg FROM gonderi ORDER BY agirlik_kg DESC;

-- @example coklu
SELECT sehir, gonderi_no, agirlik_kg FROM gonderi
ORDER BY sehir, agirlik_kg DESC;

-- @example esitlik
SELECT gonderi_no, agirlik_kg FROM gonderi
WHERE agirlik_kg < 3
ORDER BY agirlik_kg, gonderi_no;

-- ===== NULLs =====

-- @example null-artan
SELECT gonderi_no, teslim_tarihi FROM gonderi ORDER BY teslim_tarihi;

-- @example null-azalan
SELECT gonderi_no, teslim_tarihi FROM gonderi ORDER BY teslim_tarihi DESC;

-- @example nulls-last
SELECT gonderi_no, teslim_tarihi FROM gonderi
ORDER BY teslim_tarihi DESC NULLS LAST;

-- ===== What can be sorted on =====

-- @example etiket
SELECT gonderi_no, round(ucret / agirlik_kg, 2) AS kg_ucreti
FROM gonderi
ORDER BY kg_ucreti DESC;

-- @example numara
SELECT gonderi_no, round(ucret / agirlik_kg, 2) AS kg_ucreti
FROM gonderi
ORDER BY 2 DESC;

-- @example etiket-ifade-hata error
SELECT gonderi_no, round(ucret / agirlik_kg, 2) AS kg_ucreti
FROM gonderi
ORDER BY kg_ucreti * 2;

-- @example secilmeyen
SELECT gonderi_no, sehir FROM gonderi ORDER BY ucret DESC;

-- @example distinct-hata error
SELECT DISTINCT sehir FROM gonderi ORDER BY ucret;

-- @example ifade
SELECT gonderi_no, teslim_tarihi FROM gonderi
ORDER BY teslim_tarihi IS NOT NULL, gonderi_no;

-- ===== Turkish order =====

-- @example harmanlama-c
SELECT sehir, gonderi_no FROM gonderi ORDER BY sehir, gonderi_no;

-- @example harmanlama-tr
SELECT sehir, gonderi_no FROM gonderi ORDER BY sehir COLLATE "tr-TR-x-icu", gonderi_no;

-- 9.25 Subquery Expressions
-- Hızlı Kargo: which customers sent something, which never did, which
-- shipments are heavier than average. Kiosk shipments have no customer.

-- @example kurulum
CREATE TABLE musteriler (id int PRIMARY KEY, ad text NOT NULL);
INSERT INTO musteriler VALUES (1, 'Deniz'), (2, 'Selin'), (3, 'Murat'), (4, 'Ece');
CREATE TABLE gonderiler (
  takip      text PRIMARY KEY,
  musteri_id int REFERENCES musteriler,   -- NULL: kiosktan, müşterisiz
  kg         numeric(5,1) NOT NULL
);
INSERT INTO gonderiler VALUES
  ('HK-1', 1,    2.5),
  ('HK-2', 1,   12.0),
  ('HK-3', 3,    0.8),
  ('HK-4', NULL, 5.0);
SELECT * FROM gonderiler ORDER BY takip;

-- @example exists
SELECT m.ad
FROM musteriler AS m
WHERE EXISTS (SELECT 1 FROM gonderiler AS g WHERE g.musteri_id = m.id)
ORDER BY m.id;

-- @example in
SELECT ad
FROM musteriler
WHERE id IN (SELECT musteri_id FROM gonderiler)
ORDER BY id;

-- @example not-in
SELECT ad
FROM musteriler
WHERE id NOT IN (SELECT musteri_id FROM gonderiler)
ORDER BY id;

-- @example not-in-neden
SELECT 2 NOT IN (1, 3)       AS null_yok,
       2 NOT IN (1, 3, NULL) AS null_var;

-- @example not-exists
SELECT m.ad
FROM musteriler AS m
WHERE NOT EXISTS (SELECT 1 FROM gonderiler AS g WHERE g.musteri_id = m.id)
ORDER BY m.id;

-- @example skaler
SELECT takip, kg,
       (SELECT round(avg(kg), 2) FROM gonderiler) AS ortalama
FROM gonderiler
WHERE kg > (SELECT avg(kg) FROM gonderiler)
ORDER BY takip;

-- @example skaler-hata error
SELECT ad, (SELECT takip FROM gonderiler AS g WHERE g.musteri_id = m.id) AS gonderi
FROM musteriler AS m;

-- @example iliskili
SELECT m.ad,
       (SELECT count(*) FROM gonderiler AS g WHERE g.musteri_id = m.id) AS gonderi,
       (SELECT max(kg)  FROM gonderiler AS g WHERE g.musteri_id = m.id) AS en_agir
FROM musteriler AS m
ORDER BY m.id;

-- @example any-all
SELECT takip, kg,
       kg > ANY (SELECT kg FROM gonderiler WHERE musteri_id = 1) AS birinden_agir,
       kg > ALL (SELECT kg FROM gonderiler WHERE musteri_id = 1) AS hepsinden_agir,
       kg > ALL (SELECT kg FROM gonderiler WHERE musteri_id = 4) AS bos_kume
FROM gonderiler
ORDER BY takip;

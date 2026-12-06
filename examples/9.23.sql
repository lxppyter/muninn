-- 9.23 Window Functions
-- Cüzdan: each spending row should also show the account's total, a
-- running balance, the change from the previous spending and a ranking.

-- @example kurulum
CREATE TABLE harcamalar (
  id       int PRIMARY KEY,
  hesap    text NOT NULL,
  gun      date NOT NULL,
  kategori text NOT NULL,
  tutar    numeric(8,2) NOT NULL
);
INSERT INTO harcamalar VALUES
  (1, 'Ayla',  '2026-12-01', 'market',   400.00),
  (2, 'Ayla',  '2026-12-02', 'ulaşım',    60.00),
  (3, 'Ayla',  '2026-12-02', 'kafe',     140.00),
  (4, 'Ayla',  '2026-12-04', 'market',   400.00),
  (5, 'Ayla',  '2026-12-05', 'fatura',   900.00),
  (6, 'Burak', '2026-12-01', 'kafe',      90.00),
  (7, 'Burak', '2026-12-03', 'market',   250.00),
  (8, 'Burak', '2026-12-05', 'ulaşım',    60.00);
SELECT * FROM harcamalar ORDER BY id;

-- @example group-by
SELECT hesap, sum(tutar) AS toplam
FROM harcamalar
GROUP BY hesap
ORDER BY hesap;

-- @example over
SELECT id, hesap, kategori, tutar,
       sum(tutar) OVER (PARTITION BY hesap) AS hesap_toplami,
       round(100 * tutar / sum(tutar) OVER (PARTITION BY hesap), 1) AS yuzde
FROM harcamalar
ORDER BY id;

-- @example sirala
SELECT hesap, kategori, tutar,
       row_number() OVER w AS row_number,
       rank()       OVER w AS rank,
       dense_rank() OVER w AS dense_rank
FROM harcamalar
WHERE hesap = 'Ayla'
WINDOW w AS (ORDER BY tutar DESC)
ORDER BY tutar DESC, id;

-- @example where-hata error
SELECT hesap, tutar, row_number() OVER (PARTITION BY hesap ORDER BY tutar DESC) AS sira
FROM harcamalar
WHERE row_number() OVER (PARTITION BY hesap ORDER BY tutar DESC) <= 2;

-- @example top-n
SELECT hesap, kategori, tutar
FROM (SELECT *, row_number() OVER (PARTITION BY hesap ORDER BY tutar DESC, id) AS sira
      FROM harcamalar) AS t
WHERE sira <= 2
ORDER BY hesap, sira;

-- @example kumulatif
SELECT id, hesap, gun, tutar,
       sum(tutar) OVER (PARTITION BY hesap ORDER BY gun) AS birikimli
FROM harcamalar
WHERE hesap = 'Ayla'
ORDER BY gun, id;

-- @example kumulatif-rows
SELECT id, hesap, gun, tutar,
       sum(tutar) OVER (PARTITION BY hesap ORDER BY gun, id
                        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS birikimli
FROM harcamalar
WHERE hesap = 'Ayla'
ORDER BY gun, id;

-- @example lag
SELECT hesap, gun, tutar,
       lag(tutar) OVER (PARTITION BY hesap ORDER BY gun, id)         AS onceki,
       tutar - lag(tutar) OVER (PARTITION BY hesap ORDER BY gun, id) AS fark,
       lead(gun)  OVER (PARTITION BY hesap ORDER BY gun, id)         AS sonraki_gun
FROM harcamalar
ORDER BY hesap, gun, id;

-- @example hareketli
SELECT gun, sum(tutar) AS gunluk,
       round(avg(sum(tutar)) OVER (ORDER BY gun ROWS BETWEEN 2 PRECEDING AND CURRENT ROW), 2) AS son_3_gun_ort
FROM harcamalar
GROUP BY gun
ORDER BY gun;

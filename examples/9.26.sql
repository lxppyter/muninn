-- 9.26 Row and Array Comparisons
-- Martı Otel: the front desk filters by a list of rooms chosen in the app,
-- and the reservation list is paged by (check-in date, id).

-- @example kurulum
CREATE TABLE rezervasyonlar (
  id     int PRIMARY KEY,
  giris  date NOT NULL,
  oda    int NOT NULL,
  misafir text NOT NULL
);
INSERT INTO rezervasyonlar VALUES
  (1, '2026-12-10', 101, 'Elif'),
  (2, '2026-12-11', 205, 'Okan'),
  (3, '2026-12-12', 312, 'Nur'),
  (4, '2026-12-10', 101, 'Ali'),
  (5, '2026-12-10', 207, 'Deniz'),
  (6, '2026-12-11', 205, 'Selin');
SELECT * FROM rezervasyonlar ORDER BY giris, id;

-- @example in-liste
SELECT id, oda, misafir
FROM rezervasyonlar
WHERE oda IN (101, 205)
ORDER BY id;

-- @example any-dizi
SELECT id, oda, misafir
FROM rezervasyonlar
WHERE oda = ANY ('{101,205}'::int[])
ORDER BY id;

-- @example bos-dizi
SELECT count(*) AS bos_dizi_ile
FROM rezervasyonlar
WHERE oda = ANY ('{}'::int[]);

-- @example bos-in error
SELECT count(*) FROM rezervasyonlar WHERE oda IN ();

-- @example satir
SELECT ('2026-12-10', 3) < ('2026-12-11', 1) AS ilk_alan_karar_verdi,
       ('2026-12-10', 3) < ('2026-12-10', 5) AS esitse_ikinciye_bakti;

-- @example ilk-sayfa
SELECT id, giris, misafir
FROM rezervasyonlar
ORDER BY giris, id
LIMIT 3;

-- @example sayfa-yanlis
SELECT id, giris, misafir
FROM rezervasyonlar
WHERE giris >= '2026-12-10' AND id > 5
ORDER BY giris, id
LIMIT 3;

-- @example sayfa-dogru
SELECT id, giris, misafir
FROM rezervasyonlar
WHERE (giris, id) > ('2026-12-10', 5)
ORDER BY giris, id
LIMIT 3;

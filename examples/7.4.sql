-- 7.4 Combining Queries (UNION, INTERSECT, EXCEPT)
-- Patili Veteriner: two branches kept their own visit tables. Which owners
-- came to either branch, to both, or to only one?

-- @example kurulum
CREATE TABLE kadikoy_ziyaret (
    ziyaret_id  integer PRIMARY KEY,
    sahip       text NOT NULL,
    hayvan      text NOT NULL,
    tarih       date NOT NULL
);
CREATE TABLE besiktas_ziyaret (
    ziyaret_id  integer PRIMARY KEY,
    sahip       text NOT NULL,
    hayvan      text NOT NULL,
    tarih       date NOT NULL
);
CREATE TABLE online_kayit (
    sahip       text PRIMARY KEY
);
INSERT INTO kadikoy_ziyaret VALUES
    (1, 'Deniz', 'Pamuk',   '2026-11-02'),
    (2, 'Ege',   'Duman',   '2026-11-05'),
    (3, 'Deniz', 'Pamuk',   '2026-11-12'),
    (4, 'Selin', 'Fındık',  '2026-11-20'),
    (5, 'Deniz', 'Karamel', '2026-11-28');
INSERT INTO besiktas_ziyaret VALUES
    (1, 'Ege',   'Duman',   '2026-11-03'),
    (2, 'Mert',  'Zeytin',  '2026-11-09'),
    (3, 'Deniz', 'Pamuk',   '2026-11-15'),
    (4, 'Ege',   'Duman',   '2026-11-22'),
    (5, 'Deniz', 'Pamuk',   '2026-11-30');
INSERT INTO online_kayit VALUES ('Ege'), ('Selin');

-- ===== UNION =====

-- @example union
SELECT sahip FROM kadikoy_ziyaret
UNION
SELECT sahip FROM besiktas_ziyaret
ORDER BY sahip;

-- @example union-all
SELECT sahip FROM kadikoy_ziyaret
UNION ALL
SELECT sahip FROM besiktas_ziyaret
ORDER BY sahip;

-- @example kaynak-kolonu
SELECT sahip AS kisi, 'Kadıköy' AS sube FROM kadikoy_ziyaret
UNION
SELECT sahip, 'Beşiktaş' FROM besiktas_ziyaret
ORDER BY kisi, sube;

-- ===== INTERSECT =====

-- @example intersect
SELECT sahip FROM kadikoy_ziyaret
INTERSECT
SELECT sahip FROM besiktas_ziyaret
ORDER BY sahip;

-- @example intersect-all
SELECT sahip FROM kadikoy_ziyaret
INTERSECT ALL
SELECT sahip FROM besiktas_ziyaret
ORDER BY sahip;

-- ===== EXCEPT =====

-- @example except
SELECT sahip FROM kadikoy_ziyaret
EXCEPT
SELECT sahip FROM besiktas_ziyaret;

-- @example except-ters
SELECT sahip FROM besiktas_ziyaret
EXCEPT
SELECT sahip FROM kadikoy_ziyaret;

-- @example except-all
SELECT sahip FROM kadikoy_ziyaret
EXCEPT ALL
SELECT sahip FROM besiktas_ziyaret
ORDER BY sahip;

-- @example iki-kolon
SELECT sahip, hayvan FROM kadikoy_ziyaret
EXCEPT
SELECT sahip, hayvan FROM besiktas_ziyaret
ORDER BY sahip, hayvan;

-- @example null-esit
SELECT NULL::text AS deger
INTERSECT
SELECT NULL::text;

-- ===== Rules =====

-- @example kolon-sayisi-hata error
SELECT sahip, hayvan FROM kadikoy_ziyaret
UNION
SELECT sahip FROM besiktas_ziyaret;

-- @example tip-hata error
SELECT sahip FROM kadikoy_ziyaret
UNION
SELECT tarih FROM besiktas_ziyaret;

-- @example order-ifade-hata error
SELECT sahip FROM kadikoy_ziyaret
UNION
SELECT sahip FROM besiktas_ziyaret
ORDER BY upper(sahip);

-- ===== Precedence and parentheses =====

-- @example oncelik
SELECT sahip FROM kadikoy_ziyaret
UNION
SELECT sahip FROM besiktas_ziyaret
INTERSECT
SELECT sahip FROM online_kayit
ORDER BY sahip;

-- @example parantez
(SELECT sahip FROM kadikoy_ziyaret
 UNION
 SELECT sahip FROM besiktas_ziyaret)
INTERSECT
SELECT sahip FROM online_kayit
ORDER BY sahip;

-- @example limit-parantez
(SELECT 'Kadıköy' AS sube, sahip, tarih FROM kadikoy_ziyaret ORDER BY tarih DESC LIMIT 1)
UNION ALL
(SELECT 'Beşiktaş', sahip, tarih FROM besiktas_ziyaret ORDER BY tarih DESC LIMIT 1);

-- 39.2 Views and the Rule System
-- Veteriner: a view is an empty relation with a _RETURN rule; the planner
-- flattens it; simple views are updatable (and WITH CHECK OPTION); a
-- view's column list is fixed when it is created.

-- @example kurulum
CREATE TABLE hayvanlar (
  id    int PRIMARY KEY,
  ad    text NOT NULL,
  tur   text NOT NULL,
  sahip text NOT NULL
);
CREATE TABLE muayeneler (
  id        int PRIMARY KEY,
  hayvan_id int NOT NULL REFERENCES hayvanlar,
  tarih     date NOT NULL,
  ucret     numeric(8,2) NOT NULL
);
INSERT INTO hayvanlar VALUES
  (1, 'Karabaş', 'köpek', 'Ayşe'), (2, 'Tekir', 'kedi', 'Mehmet'),
  (3, 'Pamuk', 'kedi', 'Ayşe'),    (4, 'Zeytin', 'köpek', 'Zeynep');
INSERT INTO muayeneler VALUES
  (1, 1, '2026-05-02', 450), (2, 2, '2026-05-03', 300),
  (3, 1, '2026-05-20', 900), (4, 4, '2026-06-01', 450);

-- @example view
CREATE VIEW kopekler AS
SELECT id, ad, tur, sahip FROM hayvanlar WHERE tur = 'köpek';

SELECT * FROM kopekler ORDER BY id;

-- @example return
SELECT c.relname AS ad, c.relkind AS tur, c.relpages AS sayfa,
       r.rulename AS kural, r.ev_type AS olay, r.is_instead AS yerine
FROM pg_class c JOIN pg_rewrite r ON r.ev_class = c.oid
WHERE c.relname = 'kopekler';

-- @example duzlesme
EXPLAIN (COSTS OFF)
SELECT k.ad, m.tarih, m.ucret
FROM kopekler k JOIN muayeneler m ON m.hayvan_id = k.id
WHERE k.sahip = 'Ayşe';

-- @example guncelle
UPDATE kopekler SET sahip = 'Zeynep Kaya' WHERE id = 4;
SELECT * FROM hayvanlar WHERE id = 4;

-- @example kayan-satir
INSERT INTO kopekler (id, ad, tur, sahip) VALUES (5, 'Boncuk', 'kedi', 'Can');
SELECT * FROM kopekler ORDER BY id;
SELECT * FROM hayvanlar WHERE id = 5;

-- @example check-option error
CREATE VIEW kediler AS
SELECT id, ad, tur, sahip FROM hayvanlar WHERE tur = 'kedi'
WITH CHECK OPTION;

UPDATE kediler SET tur = 'köpek' WHERE id = 2;

-- @example guncellenemez error
CREATE VIEW hayvan_ozeti AS
SELECT h.id, h.ad, count(m.id) AS muayene, sum(m.ucret) AS toplam
FROM hayvanlar h LEFT JOIN muayeneler m ON m.hayvan_id = h.id
GROUP BY h.id, h.ad;

UPDATE hayvan_ozeti SET ad = 'Karabaş II' WHERE id = 1;

-- @example yildiz
CREATE VIEW tum_hayvanlar AS SELECT * FROM hayvanlar;
ALTER TABLE hayvanlar ADD COLUMN dogum date;

SELECT * FROM tum_hayvanlar WHERE id = 1;
SELECT pg_get_viewdef('tum_hayvanlar');

-- 39.7 Rules Versus Triggers
-- Veteriner: when an animal record is deleted its vaccinations go too. A rule
-- adds one extra command; a trigger runs once per row. A rule that rewrites
-- to NOTHING discards data silently; a trigger can raise an error.

-- @example kurulum
CREATE TABLE hayvanlar (id int PRIMARY KEY, ad text NOT NULL, arsiv boolean NOT NULL);
CREATE TABLE asilar (id int PRIMARY KEY, hayvan_id int NOT NULL, asi text NOT NULL);
CREATE INDEX ON asilar (hayvan_id);
INSERT INTO hayvanlar SELECT g, 'Hayvan ' || g, g <= 2000 FROM generate_series(1, 10000) g;
INSERT INTO asilar SELECT g, (g - 1) / 3 + 1, 'aşı ' || g FROM generate_series(1, 30000) g;
ANALYZE hayvanlar, asilar;

-- @example kural
CREATE RULE asi_sil_kural AS ON DELETE TO hayvanlar
DO ALSO DELETE FROM asilar WHERE hayvan_id = OLD.id;

EXPLAIN (COSTS OFF) DELETE FROM hayvanlar WHERE arsiv;

-- @example kural-calistir
BEGIN;
DELETE FROM hayvanlar WHERE arsiv;
SELECT count(*) AS kalan_asi FROM asilar;
ROLLBACK;

DROP RULE asi_sil_kural ON hayvanlar;

-- @example tetik
CREATE FUNCTION asi_sil() RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  DELETE FROM asilar WHERE hayvan_id = OLD.id;
  RETURN OLD;
END
$$;

CREATE TRIGGER asi_sil AFTER DELETE ON hayvanlar
FOR EACH ROW EXECUTE FUNCTION asi_sil();

EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
DELETE FROM hayvanlar WHERE arsiv;

SELECT count(*) AS kalan_asi FROM asilar;

-- @example sessiz
CREATE TABLE randevular (id int PRIMARY KEY, saat time NOT NULL);

CREATE RULE mesai_disi AS ON INSERT TO randevular
WHERE NEW.saat NOT BETWEEN '09:00' AND '18:00'
DO INSTEAD NOTHING;

INSERT INTO randevular VALUES (1, '10:00'), (2, '22:30');
SELECT * FROM randevular ORDER BY id;

-- @example hata error
DROP RULE mesai_disi ON randevular;

CREATE FUNCTION mesai_kontrol() RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  IF NEW.saat NOT BETWEEN '09:00' AND '18:00' THEN
    RAISE EXCEPTION 'Randevu saati mesai dışında: %', NEW.saat;
  END IF;
  RETURN NEW;
END
$$;

CREATE TRIGGER mesai_kontrol BEFORE INSERT ON randevular
FOR EACH ROW EXECUTE FUNCTION mesai_kontrol();

INSERT INTO randevular VALUES (3, '11:00'), (4, '22:30');

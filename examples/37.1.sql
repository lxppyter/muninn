-- 37.1 Overview of Trigger Behavior
-- Otel: reservations. BEFORE row triggers fix data or skip a row, row vs
-- statement triggers, alphabetical order, WHEN, transition tables,
-- INSTEAD OF on a view, TRUNCATE only per statement.

-- @example kurulum
CREATE TABLE rezervasyonlar (
  id      int  PRIMARY KEY,
  misafir text NOT NULL,
  oda     int  NOT NULL,
  giris   date NOT NULL,
  cikis   date NOT NULL,
  gece    int,
  durum   text NOT NULL DEFAULT 'bekliyor'
);
CREATE TABLE olay_kaydi (
  sira  int GENERATED ALWAYS AS IDENTITY,
  olay  text NOT NULL
);

-- @example before
CREATE FUNCTION rezervasyon_duzelt() RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.misafir := initcap(trim(NEW.misafir));
  NEW.gece    := NEW.cikis - NEW.giris;
  RETURN NEW;                       -- this row is what gets written
END
$$;

CREATE TRIGGER rezervasyon_duzelt
BEFORE INSERT OR UPDATE ON rezervasyonlar
FOR EACH ROW EXECUTE FUNCTION rezervasyon_duzelt();

INSERT INTO rezervasyonlar (id, misafir, oda, giris, cikis) VALUES
  (1, '  ayşe TOPAL ', 101, '2026-07-01', '2026-07-04'),
  (2, 'mehmet kaya',    102, '2026-07-02', '2026-07-03'),
  (3, 'ZEYNEP ak',      101, '2026-07-10', '2026-07-15');
UPDATE rezervasyonlar SET durum = 'odendi' WHERE id = 1;

SELECT id, misafir, oda, gece, durum FROM rezervasyonlar ORDER BY id;

-- @example null-atla
CREATE FUNCTION odenmisi_silme() RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  IF OLD.durum = 'odendi' THEN
    RETURN NULL;                    -- skip this row, no error
  END IF;
  RETURN OLD;
END
$$;

CREATE TRIGGER odenmisi_silme
BEFORE DELETE ON rezervasyonlar
FOR EACH ROW EXECUTE FUNCTION odenmisi_silme();

DELETE FROM rezervasyonlar WHERE id IN (1, 2) RETURNING id AS silinen;
SELECT id, misafir, durum FROM rezervasyonlar ORDER BY id;

-- @example seviye
CREATE FUNCTION olay_yaz() RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  INSERT INTO olay_kaydi (olay)
  VALUES (TG_WHEN || ' ' || TG_OP || ' ' || TG_LEVEL ||
          CASE WHEN TG_LEVEL = 'ROW' THEN ' id=' || NEW.id ELSE '' END);
  RETURN NULL;                      -- ignored for AFTER triggers
END
$$;

CREATE TRIGGER satir_kaydi AFTER UPDATE ON rezervasyonlar
FOR EACH ROW EXECUTE FUNCTION olay_yaz();
CREATE TRIGGER komut_kaydi AFTER UPDATE ON rezervasyonlar
FOR EACH STATEMENT EXECUTE FUNCTION olay_yaz();

UPDATE rezervasyonlar SET durum = 'onaylandi' WHERE durum = 'bekliyor';
UPDATE rezervasyonlar SET durum = 'iptal' WHERE oda = 999;

SELECT sira, olay FROM olay_kaydi ORDER BY sira;

-- @example sira
CREATE FUNCTION not_ekle() RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.durum := NEW.durum || ' > ' || TG_NAME;
  RETURN NEW;
END
$$;

CREATE TRIGGER zz_son   BEFORE UPDATE ON rezervasyonlar FOR EACH ROW EXECUTE FUNCTION not_ekle();
CREATE TRIGGER aa_ilk   BEFORE UPDATE ON rezervasyonlar FOR EACH ROW EXECUTE FUNCTION not_ekle();
CREATE TRIGGER mm_orta  BEFORE UPDATE ON rezervasyonlar FOR EACH ROW EXECUTE FUNCTION not_ekle();

UPDATE rezervasyonlar SET durum = 'kontrol' WHERE id = 1 RETURNING durum;

DROP TRIGGER zz_son ON rezervasyonlar;
DROP TRIGGER aa_ilk ON rezervasyonlar;
DROP TRIGGER mm_orta ON rezervasyonlar;
DROP TRIGGER satir_kaydi ON rezervasyonlar;
DROP TRIGGER komut_kaydi ON rezervasyonlar;

-- @example when
TRUNCATE olay_kaydi;

CREATE FUNCTION oda_degisti() RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  INSERT INTO olay_kaydi (olay) VALUES (format('id=%s: oda %s -> %s', NEW.id, OLD.oda, NEW.oda));
  RETURN NULL;
END
$$;

CREATE TRIGGER oda_degisti AFTER UPDATE ON rezervasyonlar
FOR EACH ROW
WHEN (OLD.oda IS DISTINCT FROM NEW.oda)
EXECUTE FUNCTION oda_degisti();

UPDATE rezervasyonlar SET durum = 'odendi';            -- no room changes
UPDATE rezervasyonlar SET oda = 105 WHERE id = 3;      -- one room change

SELECT olay FROM olay_kaydi ORDER BY sira;

-- @example gecis
CREATE FUNCTION toplu_ozet() RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  INSERT INTO olay_kaydi (olay)
  SELECT format('%s yeni rezervasyon, toplam %s gece', count(*), sum(gece)) FROM yeniler;
  RETURN NULL;
END
$$;

CREATE TRIGGER toplu_ozet AFTER INSERT ON rezervasyonlar
REFERENCING NEW TABLE AS yeniler
FOR EACH STATEMENT EXECUTE FUNCTION toplu_ozet();

INSERT INTO rezervasyonlar (id, misafir, oda, giris, cikis) VALUES
  (4, 'can demir', 201, '2026-08-01', '2026-08-08'),
  (5, 'ece su',    202, '2026-08-03', '2026-08-05');

SELECT olay FROM olay_kaydi ORDER BY sira DESC LIMIT 1;

-- @example instead-of
CREATE VIEW doluluk AS
SELECT oda, misafir, giris, cikis FROM rezervasyonlar;

CREATE FUNCTION doluluk_ekle() RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  INSERT INTO rezervasyonlar (id, misafir, oda, giris, cikis)
  VALUES ((SELECT max(id) + 1 FROM rezervasyonlar), NEW.misafir, NEW.oda, NEW.giris, NEW.cikis);
  RETURN NEW;
END
$$;

CREATE TRIGGER doluluk_ekle INSTEAD OF INSERT ON doluluk
FOR EACH ROW EXECUTE FUNCTION doluluk_ekle();

INSERT INTO doluluk VALUES (301, 'deniz er', '2026-09-01', '2026-09-02');
SELECT id, misafir, oda, gece, durum FROM rezervasyonlar WHERE oda = 301;

-- @example truncate-satir error
CREATE TRIGGER truncate_kaydi BEFORE TRUNCATE ON rezervasyonlar
FOR EACH ROW EXECUTE FUNCTION olay_yaz();

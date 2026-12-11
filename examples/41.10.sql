-- 41.10 Trigger Functions
-- Cüzdan: accounts. A BEFORE trigger that checks and stamps rows, NULL to
-- skip a row, the TG_ variables, an AFTER audit trigger whose return value
-- is ignored, transition tables, and an event trigger.

-- @example kurulum
CREATE TABLE hesaplar (
  id        int PRIMARY KEY,
  sahip     text NOT NULL,
  bakiye    numeric(12,2) NOT NULL,
  surum     int NOT NULL DEFAULT 0,
  kapali    boolean NOT NULL DEFAULT false
);
CREATE TABLE denetim (islem text, hesap int, eski numeric, yeni numeric);

-- @example arguman error
CREATE FUNCTION yanlis_tetik(esik int) RETURNS trigger
LANGUAGE plpgsql
AS $$ BEGIN RETURN NEW; END $$;

-- @example before
CREATE FUNCTION hesap_kontrol() RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  IF NEW.bakiye < 0 THEN
    RAISE EXCEPTION '% bakiyesi eksiye düşemez (%)', NEW.sahip, NEW.bakiye;
  END IF;
  NEW.sahip := initcap(NEW.sahip);
  NEW.surum := COALESCE(OLD.surum, 0) + 1;
  RETURN NEW;
END
$$;

CREATE TRIGGER hesap_kontrol BEFORE INSERT OR UPDATE ON hesaplar
  FOR EACH ROW EXECUTE FUNCTION hesap_kontrol();

INSERT INTO hesaplar (id, sahip, bakiye) VALUES (1, 'deniz kaya', 500), (2, 'ece tan', 120);
UPDATE hesaplar SET bakiye = bakiye - 100 WHERE id = 1;
SELECT * FROM hesaplar ORDER BY id;

-- @example before-hata error
UPDATE hesaplar SET bakiye = bakiye - 200 WHERE id = 2;

-- @example null-atla
CREATE FUNCTION kapali_silinmez() RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  IF NOT OLD.kapali THEN
    RAISE NOTICE '% açık, silinmedi', OLD.sahip;
    RETURN NULL;
  END IF;
  RETURN OLD;
END
$$;

CREATE TRIGGER kapali_silinmez BEFORE DELETE ON hesaplar
  FOR EACH ROW EXECUTE FUNCTION kapali_silinmez();

DELETE FROM hesaplar WHERE id = 2;
SELECT id, sahip FROM hesaplar ORDER BY id;

-- @example degiskenler
CREATE FUNCTION tetik_bilgisi() RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  RAISE NOTICE '% | % % % | tablo % | argüman % adet: %, olmayan: % | NEW boş mu: %',
    TG_NAME, TG_WHEN, TG_LEVEL, TG_OP, TG_TABLE_NAME,
    TG_NARGS, TG_ARGV[0], TG_ARGV[5], NEW IS NULL;
  RETURN NULL;
END
$$;

CREATE TRIGGER satir_bilgi AFTER UPDATE ON hesaplar
  FOR EACH ROW EXECUTE FUNCTION tetik_bilgisi('satır');
CREATE TRIGGER komut_bilgi AFTER UPDATE ON hesaplar
  FOR EACH STATEMENT EXECUTE FUNCTION tetik_bilgisi();

UPDATE hesaplar SET bakiye = bakiye + 1;

DROP TRIGGER satir_bilgi ON hesaplar;
DROP TRIGGER komut_bilgi ON hesaplar;

-- @example after
CREATE FUNCTION denetle() RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    INSERT INTO denetim VALUES ('I', NEW.id, NULL, NEW.bakiye);
  ELSIF TG_OP = 'UPDATE' THEN
    INSERT INTO denetim VALUES ('U', NEW.id, OLD.bakiye, NEW.bakiye);
    NEW.bakiye := 0;
  ELSE
    INSERT INTO denetim VALUES ('D', OLD.id, OLD.bakiye, NULL);
  END IF;
  RETURN NEW;
END
$$;

CREATE TRIGGER denetle AFTER INSERT OR UPDATE OR DELETE ON hesaplar
  FOR EACH ROW EXECUTE FUNCTION denetle();

UPDATE hesaplar SET bakiye = bakiye + 50 WHERE id = 1;
INSERT INTO hesaplar (id, sahip, bakiye) VALUES (3, 'can er', 75);
SELECT id, bakiye FROM hesaplar ORDER BY id;
SELECT * FROM denetim;

-- @example gecis-tablosu
CREATE FUNCTION toplu_denetim() RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
  adet int;
  fark numeric;
BEGIN
  SELECT count(*), sum(y.bakiye - e.bakiye) INTO adet, fark
  FROM yeni y JOIN eski e USING (id);
  RAISE NOTICE '% hesap değişti, toplam fark %', adet, fark;
  RETURN NULL;
END
$$;

CREATE TRIGGER toplu_denetim AFTER UPDATE ON hesaplar
  REFERENCING OLD TABLE AS eski NEW TABLE AS yeni
  FOR EACH STATEMENT EXECUTE FUNCTION toplu_denetim();

UPDATE hesaplar SET bakiye = bakiye * 1.10;

-- @example olay
CREATE FUNCTION ispiyon() RETURNS event_trigger
LANGUAGE plpgsql
AS $$
BEGIN
  RAISE NOTICE 'ispiyon: % %', TG_EVENT, TG_TAG;
END
$$;

CREATE EVENT TRIGGER ispiyon ON ddl_command_start EXECUTE FUNCTION ispiyon();

CREATE TABLE kartlar (no text);
ALTER TABLE kartlar ADD COLUMN son_kullanma date;
DROP TABLE kartlar;

DROP EVENT TRIGGER ispiyon;

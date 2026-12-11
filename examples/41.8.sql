-- 41.8 Transaction Management
-- Market: a nightly stock job. COMMIT and ROLLBACK inside a procedure,
-- a SELECT in between blocks it, no COMMIT inside an EXCEPTION block,
-- AND CHAIN keeps the isolation level, cursor loops and COMMIT, no SAVEPOINT.

-- @example kurulum
CREATE TABLE stok (urun text PRIMARY KEY, adet int NOT NULL);
INSERT INTO stok VALUES ('çay', 40), ('şeker', 0), ('un', 12), ('pirinç', 0), ('yağ', 7);
CREATE TABLE sayim_kaydi (no int, urun text);
CREATE PROCEDURE ic_proc() LANGUAGE plpgsql AS $$ BEGIN COMMIT; END $$;

-- @example commit-rollback tek-tek
CREATE PROCEDURE deneme_dongusu()
LANGUAGE plpgsql
AS $$
BEGIN
  FOR i IN 0..9 LOOP
    INSERT INTO sayim_kaydi (no) VALUES (i);
    IF i % 2 = 0 THEN
      COMMIT;
    ELSE
      ROLLBACK;
    END IF;
  END LOOP;
END
$$;

CALL deneme_dongusu();
SELECT string_agg(no::text, ', ' ORDER BY no) AS kalanlar FROM sayim_kaydi;

-- @example arada-select tek-tek error
CREATE FUNCTION ara_fonksiyon() RETURNS void LANGUAGE plpgsql AS $$ BEGIN CALL ic_proc(); END $$;
CREATE PROCEDURE dis_proc() LANGUAGE plpgsql AS $$ BEGIN PERFORM ara_fonksiyon(); END $$;

CALL dis_proc();

-- @example ic-ice tek-tek
CREATE PROCEDURE dis_proc2() LANGUAGE plpgsql AS $$ BEGIN CALL ic_proc(); END $$;
CALL dis_proc2();

-- @example exception-icinde tek-tek error
CREATE PROCEDURE korumali_commit()
LANGUAGE plpgsql
AS $$
BEGIN
  BEGIN
    UPDATE stok SET adet = adet - 1 WHERE urun = 'çay';
    COMMIT;
  EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'yakalandı';
    RAISE;
  END;
END
$$;

CALL korumali_commit();

-- @example savepoint error
DO $$
BEGIN
  SAVEPOINT once;
END
$$;

-- @example chain tek-tek
CREATE PROCEDURE izolasyon_zinciri()
LANGUAGE plpgsql
AS $$
BEGIN
  COMMIT;
  SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
  RAISE NOTICE '1. işlem: %', current_setting('transaction_isolation');
  COMMIT AND CHAIN;
  RAISE NOTICE '2. işlem (AND CHAIN): %', current_setting('transaction_isolation');
  COMMIT;
  RAISE NOTICE '3. işlem (düz COMMIT): %', current_setting('transaction_isolation');
END
$$;

CALL izolasyon_zinciri();

-- @example imlec-dongusu tek-tek
TRUNCATE sayim_kaydi;

CREATE PROCEDURE bitenleri_kaydet()
LANGUAGE plpgsql
AS $$
DECLARE
  r record;
BEGIN
  FOR r IN SELECT urun FROM stok WHERE adet = 0 ORDER BY urun LOOP
    INSERT INTO sayim_kaydi (urun) VALUES (r.urun);
    COMMIT;
  END LOOP;
END
$$;

CALL bitenleri_kaydet();
SELECT urun FROM sayim_kaydi ORDER BY urun;

-- @example yazan-imlec tek-tek error
CREATE PROCEDURE sifirla_ve_kaydet()
LANGUAGE plpgsql
AS $$
DECLARE
  r record;
BEGIN
  FOR r IN UPDATE stok SET adet = 100 WHERE adet = 0 RETURNING urun LOOP
    INSERT INTO sayim_kaydi (urun) VALUES (r.urun);
    COMMIT;
  END LOOP;
END
$$;

CALL sifirla_ve_kaydet();

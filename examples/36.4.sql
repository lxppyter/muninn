-- 36.4 User-Defined Procedures
-- Cüzdan: a transfer procedure with an OUT parameter, called with CALL;
-- a month-end batch that commits after every account; what a function
-- cannot do; ALTER/DROP ROUTINE.

-- @example kurulum
CREATE TABLE hesaplar (id int PRIMARY KEY, sahip text NOT NULL, bakiye numeric(12,2) NOT NULL);
INSERT INTO hesaplar VALUES (1, 'Ayşe', 1250.00), (2, 'Mehmet', 80.50), (3, 'Zeynep', 0.00);

-- @example transfer
CREATE PROCEDURE transfer(p_gonderen int, p_alici int, p_tutar numeric,
                          OUT gonderen_bakiye numeric)
LANGUAGE sql
AS $$
  UPDATE hesaplar SET bakiye = bakiye + p_tutar WHERE id = p_alici;
  UPDATE hesaplar SET bakiye = bakiye - p_tutar WHERE id = p_gonderen
  RETURNING bakiye;
$$;

CALL transfer(1, 3, 200, NULL);

-- @example select-ile error
SELECT transfer(1, 3, 200);

-- @example aylik
CREATE TABLE islem_kaydi (hesap int, zaman timestamptz DEFAULT now(), aciklama text);

CREATE PROCEDURE aylik_ucret(p_ucret numeric)
LANGUAGE plpgsql
AS $$
DECLARE
  h record;
BEGIN
  FOR h IN SELECT id FROM hesaplar ORDER BY id LOOP
    UPDATE hesaplar SET bakiye = bakiye - p_ucret WHERE id = h.id AND bakiye >= p_ucret;
    INSERT INTO islem_kaydi (hesap, aciklama) VALUES (h.id, 'aylık ücret');
    COMMIT;  -- each account is committed on its own
  END LOOP;
END
$$;

-- @example aylik-cagir tek-tek
CALL aylik_ucret(5);
SELECT id, sahip, bakiye FROM hesaplar ORDER BY id;

-- @example blok-icinde tek-tek error
BEGIN;
CALL aylik_ucret(5);
ROLLBACK;

-- @example fonksiyon-commit tek-tek error
CREATE FUNCTION ucret_fonksiyon() RETURNS void
LANGUAGE plpgsql
AS $$
BEGIN
  UPDATE hesaplar SET bakiye = bakiye - 1;
  COMMIT;
END
$$;
SELECT ucret_fonksiyon();

-- @example routine
SELECT proname AS ad, prokind AS tur
FROM pg_proc
WHERE proname IN ('transfer', 'aylik_ucret', 'ucret_fonksiyon')
ORDER BY proname;

ALTER ROUTINE transfer(int, int, numeric) RENAME TO hesaptan_hesaba;
DROP ROUTINE ucret_fonksiyon();

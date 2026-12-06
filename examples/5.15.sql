-- 5.15 Other Database Objects
-- Patili Veteriner Kliniği: a short tour of the objects that live next to
-- tables. Each one gets its own chapter later; here we only meet them.

-- @example kurulum
CREATE TABLE hayvan (
    hayvan_id  integer PRIMARY KEY,
    ad         text NOT NULL,
    tur        text NOT NULL,
    kilo       numeric(5,2)
);
CREATE TABLE asi (
    hayvan_id  integer REFERENCES hayvan,
    asi_adi    text,
    tarih      date
);
INSERT INTO hayvan VALUES (1, 'Pamuk', 'kedi', 4.2), (2, 'Karabaş', 'köpek', 31.5), (3, 'Limon', 'kuş', 0.08);
INSERT INTO asi VALUES (1, 'Kuduz', '2026-03-10'), (2, 'Karma', '2026-06-01'), (2, 'Kuduz', '2026-06-01');

-- ===== Views =====

-- @example gorunum
CREATE VIEW asi_takvimi AS
SELECT h.ad, a.asi_adi, a.tarih + 365 AS sonraki_doz
FROM hayvan h JOIN asi a USING (hayvan_id);
SELECT * FROM asi_takvimi ORDER BY sonraki_doz, ad;

-- @example gorunum-tanimi
SELECT pg_get_viewdef('asi_takvimi'::regclass, true);

-- ===== Functions, procedures, operators =====

-- @example fonksiyon
CREATE FUNCTION boy_sinifi(kilo numeric) RETURNS text
LANGUAGE sql IMMUTABLE
RETURN CASE WHEN kilo < 1 THEN 'minik' WHEN kilo < 10 THEN 'küçük' ELSE 'büyük' END;
SELECT ad, kilo, boy_sinifi(kilo) FROM hayvan ORDER BY hayvan_id;

-- @example prosedur
CREATE PROCEDURE asi_yap(p_hayvan integer, p_asi text, p_tarih date)
LANGUAGE sql
BEGIN ATOMIC
    INSERT INTO asi VALUES (p_hayvan, p_asi, p_tarih);
END;
CALL asi_yap(3, 'Kuş gribi', '2026-12-06');
SELECT h.ad, a.asi_adi, a.tarih FROM asi a JOIN hayvan h USING (hayvan_id)
WHERE hayvan_id = 3;

-- @example prosedur-select-hata error
SELECT asi_yap(1, 'Karma', '2026-12-06');

-- @example operator
CREATE FUNCTION ayni_ad(a text, b text) RETURNS boolean
LANGUAGE sql IMMUTABLE RETURN lower(a) = lower(b);
CREATE OPERATOR === (LEFTARG = text, RIGHTARG = text, FUNCTION = ayni_ad);
SELECT ad FROM hayvan WHERE ad === 'PAMUK';

-- ===== Data types and domains =====

-- @example enum
CREATE TYPE durum AS ENUM ('randevulu', 'muayenede', 'taburcu');
CREATE TABLE ziyaret (hayvan_id integer, durum durum);
INSERT INTO ziyaret VALUES (1, 'taburcu'), (2, 'randevulu'), (3, 'muayenede');
SELECT hayvan_id, durum FROM ziyaret ORDER BY durum;
SELECT hayvan_id, durum FROM ziyaret ORDER BY durum::text;

-- @example enum-hata error
INSERT INTO ziyaret VALUES (1, 'kayıp');

-- @example domain
CREATE DOMAIN kilo_t AS numeric(5,2) CHECK (VALUE > 0);
CREATE TABLE tarti (hayvan_id integer, olcum kilo_t);
INSERT INTO tarti VALUES (1, 4.3);
SELECT * FROM tarti;

-- @example domain-hata error
INSERT INTO tarti VALUES (2, -1);

-- ===== Triggers and rules =====

-- @example tetikleyici
CREATE TABLE kilo_gecmisi (hayvan_id integer, eski numeric, yeni numeric);
CREATE FUNCTION kilo_kaydet() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    INSERT INTO kilo_gecmisi VALUES (OLD.hayvan_id, OLD.kilo, NEW.kilo);
    RETURN NEW;
END $$;
CREATE TRIGGER kilo_degisti AFTER UPDATE OF kilo ON hayvan
    FOR EACH ROW WHEN (OLD.kilo IS DISTINCT FROM NEW.kilo)
    EXECUTE FUNCTION kilo_kaydet();
UPDATE hayvan SET kilo = 4.6 WHERE hayvan_id = 1;
UPDATE hayvan SET ad = 'Karabaş' WHERE hayvan_id = 2;
SELECT * FROM kilo_gecmisi;

-- @example kural
CREATE RULE asi_silinmez AS ON DELETE TO asi DO INSTEAD NOTHING;
DELETE FROM asi WHERE hayvan_id = 2;
SELECT count(*) AS kalan_asi FROM asi;

-- ===== Where they live =====

-- @example katalog
SELECT 'pg_class' AS katalog, relname AS ad, relkind::text AS tur
FROM pg_class WHERE relname IN ('asi_takvimi')
UNION ALL
SELECT 'pg_proc', proname, prokind::text
FROM pg_proc WHERE proname IN ('boy_sinifi', 'asi_yap', 'ayni_ad', 'kilo_kaydet')
UNION ALL
SELECT 'pg_operator', oprname, oprcode::text FROM pg_operator WHERE oprname = '==='
UNION ALL
SELECT 'pg_type', typname, typtype::text FROM pg_type WHERE typname IN ('durum', 'kilo_t')
UNION ALL
SELECT 'pg_trigger', tgname, tgrelid::regclass::text FROM pg_trigger WHERE tgname = 'kilo_degisti'
UNION ALL
SELECT 'pg_rewrite', rulename, ev_class::regclass::text FROM pg_rewrite WHERE rulename = 'asi_silinmez'
ORDER BY katalog, ad;

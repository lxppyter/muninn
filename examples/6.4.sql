-- 6.4 Returning Data from Modified Rows
-- Patili Veteriner Kliniği: the reception app needs the new animal's id,
-- the vet wants to see old and new weights, and deleted records go to an
-- archive. RETURNING gives all of that without a second query.

-- @example kurulum
CREATE TABLE hayvan (
    hayvan_id  integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cip_no     text UNIQUE NOT NULL,
    ad         text NOT NULL,
    tur        text NOT NULL,
    kilo       numeric(5,2),
    dosya_kodu text
);
CREATE FUNCTION dosya_kodu_ver() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    NEW.dosya_kodu := upper(left(NEW.tur, 3)) || '-' || NEW.hayvan_id;
    RETURN NEW;
END $$;
CREATE TRIGGER dosya_kodu BEFORE INSERT ON hayvan
    FOR EACH ROW EXECUTE FUNCTION dosya_kodu_ver();
INSERT INTO hayvan (cip_no, ad, tur, kilo) VALUES
    ('C-01', 'Pamuk', 'kedi', 4.20), ('C-02', 'Karabaş', 'köpek', 31.50), ('C-03', 'Tekir', 'kedi', 5.10);

-- ===== INSERT =====

-- @example insert-id
INSERT INTO hayvan (cip_no, ad, tur, kilo)
VALUES ('C-04', 'Limon', 'kuş', 0.08)
RETURNING hayvan_id;

-- @example insert-tetikleyici
INSERT INTO hayvan (cip_no, ad, tur, kilo)
VALUES ('C-05', 'Boncuk', 'tavşan', 1.90)
RETURNING hayvan_id, ad, dosya_kodu;

-- @example insert-select
CREATE TABLE sahiplendirme (cip_no text, ad text, tur text);
INSERT INTO sahiplendirme VALUES ('C-06', 'Zeytin', 'kedi'), ('C-07', 'Fındık', 'köpek');
INSERT INTO hayvan (cip_no, ad, tur)
SELECT cip_no, ad, tur FROM sahiplendirme
RETURNING hayvan_id, ad, dosya_kodu;

-- ===== UPDATE =====

-- @example update
UPDATE hayvan SET kilo = kilo * 1.10
WHERE tur = 'kedi'
RETURNING ad, kilo AS yeni_kilo;

-- @example old-new
UPDATE hayvan SET kilo = kilo - 1.50
WHERE ad = 'Karabaş'
RETURNING ad, old.kilo AS eski_kilo, new.kilo AS yeni_kilo,
          new.kilo - old.kilo AS fark;

-- @example old-new-ad
UPDATE hayvan SET kilo = 4.80
WHERE ad = 'Pamuk'
RETURNING WITH (OLD AS onceki, NEW AS sonraki)
          ad, onceki.kilo AS onceki_kilo, sonraki.kilo AS sonraki_kilo;

-- @example insert-old
INSERT INTO hayvan (cip_no, ad, tur, kilo)
VALUES ('C-08', 'Duman', 'kedi', 3.30)
RETURNING old.ad AS eski_ad, new.ad AS yeni_ad;

-- ===== ON CONFLICT =====

-- @example on-conflict
INSERT INTO hayvan (cip_no, ad, tur, kilo) VALUES
    ('C-01', 'Pamuk', 'kedi', 5.00),
    ('C-09', 'Kömür', 'kedi', 2.70)
ON CONFLICT (cip_no) DO UPDATE SET kilo = EXCLUDED.kilo
RETURNING hayvan_id, cip_no, old.kilo AS eski_kilo, new.kilo AS yeni_kilo;

-- @example do-select
INSERT INTO hayvan (cip_no, ad, tur) VALUES
    ('C-02', 'Karabaş', 'köpek'),
    ('C-10', 'Paşa', 'köpek')
ON CONFLICT (cip_no) DO SELECT
RETURNING cip_no, hayvan_id, old.hayvan_id AS onceden_vardi;

-- ===== DELETE =====

-- @example delete
DELETE FROM hayvan WHERE tur = 'kuş'
RETURNING *;

-- @example delete-arsiv
CREATE TABLE hayvan_arsiv (LIKE hayvan);
WITH giden AS (
    DELETE FROM hayvan WHERE tur = 'tavşan'
    RETURNING *
)
INSERT INTO hayvan_arsiv SELECT * FROM giden
RETURNING ad, dosya_kodu;

-- ===== MERGE =====

-- @example merge
CREATE TABLE tarti_listesi (cip_no text, ad text, tur text, kilo numeric(5,2));
INSERT INTO tarti_listesi VALUES ('C-03', 'Tekir', 'kedi', 5.90), ('C-11', 'Şans', 'köpek', 12.40);
MERGE INTO hayvan h USING tarti_listesi t ON h.cip_no = t.cip_no
WHEN MATCHED THEN UPDATE SET kilo = t.kilo
WHEN NOT MATCHED THEN INSERT (cip_no, ad, tur, kilo) VALUES (t.cip_no, t.ad, t.tur, t.kilo)
RETURNING merge_action(), h.cip_no, old.kilo AS eski_kilo, new.kilo AS yeni_kilo;

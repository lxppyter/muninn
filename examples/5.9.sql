-- 5.9 Privileges
-- Patili Veteriner Kliniği: the receptionist, the vets and the accountant
-- each need a different slice of the same database.

-- @setup
-- Roles are cluster-wide, so roles from an earlier run may still exist.
DO $$
DECLARE r text;
BEGIN
    FOREACH r IN ARRAY ARRAY['patili_resepsiyon', 'patili_veteriner', 'patili_muhasebe',
                             'patili_stajyer', 'patili_yonetici'] LOOP
        IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r) THEN
            EXECUTE format('DROP OWNED BY %I', r);
            EXECUTE format('DROP ROLE %I', r);
        END IF;
    END LOOP;
END $$;

-- ===== Setup =====

-- @example roller
CREATE ROLE patili_resepsiyon;
CREATE ROLE patili_veteriner;
CREATE ROLE patili_muhasebe;
CREATE ROLE patili_stajyer;
CREATE ROLE patili_yonetici;
SELECT rolname, rolsuper FROM pg_roles WHERE rolname LIKE 'patili_%' ORDER BY rolname;

-- @example kurulum
CREATE TABLE sahip (
    sahip_id  integer PRIMARY KEY,
    ad        text NOT NULL,
    telefon   text,
    tc_no     text
);
CREATE TABLE muayene (
    muayene_id  integer PRIMARY KEY,
    hayvan      text NOT NULL,
    tani        text,
    ucret       numeric(8,2)
);
CREATE TABLE fatura (
    fatura_no  integer PRIMARY KEY,
    tutar      numeric(8,2),
    odendi     boolean DEFAULT false
);
INSERT INTO sahip VALUES (1, 'Elif', '0532 111 22 33', '11111111111');
INSERT INTO muayene VALUES (100, 'Pamuk', 'kontrol', 450);
INSERT INTO fatura VALUES (500, 450, false);
SELECT tablename, tableowner FROM pg_tables
WHERE tablename IN ('sahip', 'muayene', 'fatura') ORDER BY tablename;

-- ===== No privileges yet =====

-- @example yetkisiz error
SET ROLE patili_resepsiyon;
SELECT * FROM sahip;

-- @example grant-select
GRANT SELECT ON sahip TO patili_resepsiyon;
SET ROLE patili_resepsiyon;
SELECT ad, telefon FROM sahip;
RESET ROLE;

-- @example insert-yok error
SET ROLE patili_resepsiyon;
INSERT INTO sahip VALUES (2, 'Kerem', '0533 222 33 44', NULL);

-- @example grant-insert
GRANT INSERT ON sahip TO patili_resepsiyon;
SET ROLE patili_resepsiyon;
INSERT INTO sahip VALUES (2, 'Kerem', '0533 222 33 44', NULL);
RESET ROLE;
SELECT sahip_id, ad FROM sahip ORDER BY sahip_id;

-- @example acl
SELECT relname AS tablo, relacl AS yetkiler
FROM pg_class
WHERE relname IN ('sahip', 'muayene', 'fatura')
ORDER BY relname;

-- @example acl-acik
SELECT a.grantee::regrole AS kime, a.privilege_type AS yetki,
       a.grantor::regrole AS veren, a.is_grantable AS devredebilir
FROM pg_class c, aclexplode(c.relacl) AS a
WHERE c.relname = 'sahip'
ORDER BY a.grantee::regrole::text, a.privilege_type;

-- ===== Column privileges =====

-- @example kolon-grant
GRANT SELECT (muayene_id, hayvan, tani), UPDATE (tani) ON muayene TO patili_veteriner;
SET ROLE patili_veteriner;
UPDATE muayene SET tani = 'kulak iltihabı' WHERE muayene_id = 100;
SELECT muayene_id, hayvan, tani FROM muayene;
RESET ROLE;

-- @example kolon-update-hata error
SET ROLE patili_veteriner;
UPDATE muayene SET ucret = 0 WHERE muayene_id = 100;

-- @example kolon-select-hata error
SET ROLE patili_veteriner;
SELECT * FROM muayene;

-- @example kolon-acl
SELECT attname AS kolon, attacl AS yetkiler
FROM pg_attribute
WHERE attrelid = 'muayene'::regclass AND attacl IS NOT NULL
ORDER BY attnum;

-- ===== UPDATE needs SELECT =====

-- @example update-select-yok error
GRANT UPDATE ON fatura TO patili_muhasebe;
SET ROLE patili_muhasebe;
UPDATE fatura SET odendi = true WHERE fatura_no = 500;

-- @example update-wheresiz
GRANT UPDATE ON fatura TO patili_muhasebe;
SET ROLE patili_muhasebe;
UPDATE fatura SET odendi = true;
RESET ROLE;
SELECT * FROM fatura;

-- @example update-select-var
GRANT SELECT, UPDATE ON fatura TO patili_muhasebe;
SET ROLE patili_muhasebe;
UPDATE fatura SET odendi = false WHERE fatura_no = 500;
SELECT * FROM fatura;
RESET ROLE;

-- @example has-privilege
SELECT r AS rol,
       has_table_privilege(r, 'sahip', 'SELECT')   AS sahip_okur,
       has_table_privilege(r, 'sahip', 'INSERT')   AS sahip_ekler,
       has_table_privilege(r, 'fatura', 'UPDATE')  AS fatura_gunceller,
       has_column_privilege(r, 'muayene', 'tani', 'UPDATE') AS tani_yazar
FROM unnest(ARRAY['patili_resepsiyon', 'patili_veteriner', 'patili_muhasebe']) AS r
ORDER BY r;

-- ===== PUBLIC =====

-- @example public
CREATE TABLE hizmet (ad text, fiyat numeric);
INSERT INTO hizmet VALUES ('Aşı', 600), ('Kontrol', 450);
GRANT SELECT ON hizmet TO PUBLIC;
SET ROLE patili_stajyer;
SELECT * FROM hizmet ORDER BY ad;
RESET ROLE;
SELECT relacl FROM pg_class WHERE relname = 'hizmet';

-- ===== Grant option =====

-- @example grant-option
GRANT SELECT ON sahip TO patili_veteriner WITH GRANT OPTION;
SET ROLE patili_veteriner;
GRANT SELECT ON sahip TO patili_stajyer;
RESET ROLE;
SELECT relacl FROM pg_class WHERE relname = 'sahip';

-- @example grant-option-yok
SET ROLE patili_resepsiyon;
GRANT SELECT ON sahip TO patili_stajyer;
RESET ROLE;
SELECT relacl FROM pg_class WHERE relname = 'sahip';

-- @example revoke-zincir-hata error
REVOKE GRANT OPTION FOR SELECT ON sahip FROM patili_veteriner;

-- @example revoke-cascade
REVOKE GRANT OPTION FOR SELECT ON sahip FROM patili_veteriner CASCADE;
SELECT has_table_privilege('patili_veteriner', 'sahip', 'SELECT') AS veteriner_okur,
       has_table_privilege('patili_stajyer', 'sahip', 'SELECT') AS stajyer_okur;

-- ===== Owner =====

-- @example sahiplik
ALTER TABLE hizmet OWNER TO patili_yonetici;
SELECT tableowner FROM pg_tables WHERE tablename = 'hizmet';
SELECT relacl FROM pg_class WHERE relname = 'hizmet';

-- @example sahip-kendini-kisitlar error
SET ROLE patili_yonetici;
REVOKE INSERT, UPDATE, DELETE ON hizmet FROM patili_yonetici;
INSERT INTO hizmet VALUES ('Tıraş', 300);

-- @example sahip-geri-verir
SET ROLE patili_yonetici;
REVOKE INSERT ON hizmet FROM patili_yonetici;
GRANT INSERT ON hizmet TO patili_yonetici;
INSERT INTO hizmet VALUES ('Tıraş', 300);
RESET ROLE;
SELECT ad FROM hizmet ORDER BY ad;

-- @example sema-create-yok error
SET ROLE patili_yonetici;
CREATE TABLE gecici (x int);

-- @example sahip-silebilir
GRANT CREATE ON SCHEMA public TO patili_yonetici;
SET ROLE patili_yonetici;
CREATE TABLE gecici (x int);
REVOKE ALL ON gecici FROM patili_yonetici;
DROP TABLE gecici;
RESET ROLE;
SELECT count(*) AS kalan FROM pg_tables WHERE tablename = 'gecici';

-- @example baskasi-silemez error
SET ROLE patili_resepsiyon;
DROP TABLE sahip;

-- ===== Sequences, TRUNCATE, MAINTAIN =====

-- @example serial-hata error
CREATE TABLE randevu (randevu_id serial PRIMARY KEY, hayvan text);
GRANT INSERT ON randevu TO patili_resepsiyon;
SET ROLE patili_resepsiyon;
INSERT INTO randevu (hayvan) VALUES ('Pamuk');

-- @example identity-tamam
CREATE TABLE randevu (randevu_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY, hayvan text);
GRANT INSERT ON randevu TO patili_resepsiyon;
SET ROLE patili_resepsiyon;
INSERT INTO randevu (hayvan) VALUES ('Pamuk');
RESET ROLE;
SELECT * FROM randevu;

-- @example truncate-hata error
GRANT SELECT, DELETE ON hizmet TO patili_stajyer;
SET ROLE patili_stajyer;
TRUNCATE hizmet;

-- @example stajyer-ol
SET ROLE patili_stajyer;

-- @example vacuum-yetkisiz
VACUUM fatura;

-- @example stajyer-birak
RESET ROLE;
GRANT MAINTAIN ON fatura TO patili_stajyer;
SET ROLE patili_stajyer;

-- @example vacuum-maintain
VACUUM fatura;

-- @example rol-sifirla
RESET ROLE;
SELECT current_user;

-- ===== Functions: PUBLIC can EXECUTE by default =====

-- @example fonksiyon-public
CREATE FUNCTION toplam_ciro() RETURNS numeric LANGUAGE sql
RETURN (SELECT sum(tutar) FROM fatura);
SET ROLE patili_stajyer;
SELECT has_function_privilege('toplam_ciro()', 'EXECUTE') AS calistirabilir;
RESET ROLE;

-- @example fonksiyon-calistir error
SET ROLE patili_stajyer;
SELECT toplam_ciro();

-- @example fonksiyon-revoke error
REVOKE EXECUTE ON FUNCTION toplam_ciro() FROM PUBLIC;
SET ROLE patili_stajyer;
SELECT toplam_ciro();

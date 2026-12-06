-- 9.28 System Information Functions
-- Patili Veteriner: a new DBA's first day — who am I, where am I, what can
-- the reporting role do, and how do I get the definition of an object back.

-- @setup
-- Roles are cluster-wide, so a role from an earlier run may still exist.
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'vet_rapor') THEN
        EXECUTE 'DROP OWNED BY vet_rapor';
        EXECUTE 'DROP ROLE vet_rapor';
    END IF;
END $$;

-- ===== Setup =====

-- @example nerede
SELECT current_user                          AS kullanici,
       current_database()                    AS veritabani,
       current_schema                        AS sema,
       current_setting('server_version')     AS surum,
       current_setting('server_version_num') AS surum_no;

-- @example kurulum
CREATE TABLE hastalar (
  id     int PRIMARY KEY,
  ad     text NOT NULL,
  tur    text NOT NULL CHECK (tur IN ('kedi', 'köpek', 'kuş')),
  sahip_tel text
);
CREATE INDEX hastalar_tur_idx ON hastalar (tur) WHERE tur <> 'kedi';
CREATE VIEW kopekler AS SELECT id, ad FROM hastalar WHERE tur = 'köpek';
COMMENT ON TABLE hastalar IS 'Kliniğe kayıtlı hayvanlar';
COMMENT ON COLUMN hastalar.sahip_tel IS 'Hayvan sahibinin telefonu; raporlarda gösterilmez';
CREATE ROLE vet_rapor;
GRANT SELECT (id, ad, tur) ON hastalar TO vet_rapor;
GRANT SELECT ON kopekler TO vet_rapor;
SELECT 'hazır' AS durum;

-- @example yetki
SELECT has_table_privilege('vet_rapor', 'kopekler', 'SELECT')            AS gorunum_okur,
       has_table_privilege('vet_rapor', 'hastalar', 'SELECT')            AS tablonun_tamami,
       has_column_privilege('vet_rapor', 'hastalar', 'ad', 'SELECT')      AS ad_kolonu,
       has_column_privilege('vet_rapor', 'hastalar', 'sahip_tel', 'SELECT') AS telefon_kolonu;

-- @example roller
SET ROLE vet_rapor;
SELECT current_user AS current_user, session_user AS session_user;
RESET ROLE;

-- @example tanim
SELECT pg_get_indexdef('hastalar_tur_idx'::regclass)              AS indeks,
       pg_get_viewdef('kopekler'::regclass, true)                 AS gorunum;

-- @example kisit
SELECT conname, pg_get_constraintdef(oid) AS tanim
FROM pg_constraint
WHERE conrelid = 'hastalar'::regclass
ORDER BY conname;

-- @example yorum
SELECT obj_description('hastalar'::regclass, 'pg_class') AS tablo,
       col_description('hastalar'::regclass, 4)           AS sahip_tel;

-- @example typeof
SELECT pg_typeof(42)            AS tamsayi,
       pg_typeof(10000000000)   AS buyuk,
       pg_typeof(1.5)           AS ondalik,
       pg_typeof('kedi')        AS tirnakli,
       pg_typeof(now())         AS simdi;

-- @example ayar
SELECT current_setting('TimeZone')              AS saat_dilimi,
       current_setting('work_mem')              AS work_mem,
       current_setting('vet.olmayan_ayar', true) AS olmayan;

-- @example to-regclass
SELECT to_regclass('hastalar')  AS var_olan,
       to_regclass('asilar')    AS olmayan;

-- @example regclass-hata error
SELECT 'asilar'::regclass;

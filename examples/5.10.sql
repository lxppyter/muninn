-- 5.10 Row Security Policies
-- Hızlı Kargo: every courier works on the same gonderi table,
-- but each should only see and touch their own packages.

-- @setup
-- Roles are cluster-wide, so roles from an earlier run may still exist.
DO $$
DECLARE r text;
BEGIN
    FOREACH r IN ARRAY ARRAY['kargo_ali', 'kargo_ayse', 'kargo_can', 'kargo_merkez',
                             'kargo_stajyer', 'kargo_yedek', 'kargo_uygulama'] LOOP
        IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r) THEN
            EXECUTE format('DROP OWNED BY %I', r);
            EXECUTE format('DROP ROLE %I', r);
        END IF;
    END LOOP;
END $$;

-- ===== Setup =====

-- @example roller
CREATE ROLE kargo_ali;
CREATE ROLE kargo_ayse;
CREATE ROLE kargo_can;
CREATE ROLE kargo_merkez;
CREATE ROLE kargo_stajyer;
CREATE ROLE kargo_yedek BYPASSRLS;
CREATE ROLE kargo_uygulama;
SELECT rolname, rolbypassrls FROM pg_roles WHERE rolname LIKE 'kargo_%' ORDER BY rolname;

-- @example kurulum
CREATE TABLE gonderi (
    gonderi_no  integer PRIMARY KEY,
    sube        text NOT NULL,
    kurye       text NOT NULL,
    alici       text NOT NULL,
    durum       text NOT NULL,
    arsiv       boolean NOT NULL DEFAULT false
);
INSERT INTO gonderi VALUES
    (1, 'Kadıköy',  'kargo_ali',  'Elif',   'yolda',  false),
    (2, 'Kadıköy',  'kargo_ali',  'Kerem',  'depoda', false),
    (3, 'Kadıköy',  'kargo_ayse', 'Zeynep', 'yolda',  false),
    (4, 'Beşiktaş', 'kargo_can',  'Mert',   'yolda',  false),
    (5, 'Beşiktaş', 'kargo_can',  'Selin',  'teslim', true),
    (6, 'Kadıköy',  'kargo_ayse', 'Deniz',  'teslim', true);
CREATE TABLE personel (rol text PRIMARY KEY, sube text NOT NULL);
INSERT INTO personel VALUES
    ('kargo_ali', 'Kadıköy'), ('kargo_ayse', 'Kadıköy'), ('kargo_can', 'Beşiktaş');
ALTER TABLE gonderi OWNER TO kargo_merkez;
GRANT SELECT, INSERT, UPDATE ON gonderi TO kargo_ali, kargo_ayse, kargo_can;
GRANT SELECT ON personel TO kargo_ali, kargo_ayse, kargo_can;
GRANT SELECT ON gonderi TO kargo_stajyer, kargo_yedek, kargo_uygulama;
SELECT * FROM gonderi ORDER BY gonderi_no;

-- ===== Before and after ENABLE =====

-- @example rls-yok
SET ROLE kargo_ali;
SELECT gonderi_no, kurye, alici FROM gonderi ORDER BY gonderi_no;
RESET ROLE;

-- @example rls-ac
ALTER TABLE gonderi ENABLE ROW LEVEL SECURITY;
SET ROLE kargo_ali;
SELECT count(*) AS gorunen FROM gonderi;
RESET ROLE;

-- @example rls-ac-update
SET ROLE kargo_ali;
UPDATE gonderi SET durum = 'teslim' WHERE gonderi_no = 1;
RESET ROLE;

-- @example sahip-gorur
SET ROLE kargo_merkez;
SELECT count(*) AS gorunen FROM gonderi;
RESET ROLE;

-- @example force
ALTER TABLE gonderi FORCE ROW LEVEL SECURITY;
SET ROLE kargo_merkez;
SELECT count(*) AS gorunen FROM gonderi;
RESET ROLE;
ALTER TABLE gonderi NO FORCE ROW LEVEL SECURITY;
SELECT relrowsecurity, relforcerowsecurity FROM pg_class WHERE relname = 'gonderi';

-- ===== The first policy =====

-- @example kurye-politika
CREATE POLICY kurye_kendi ON gonderi
    TO kargo_ali, kargo_ayse, kargo_can
    USING (kurye = current_user);
SET ROLE kargo_ali;
SELECT gonderi_no, alici, durum FROM gonderi ORDER BY gonderi_no;
RESET ROLE;

-- @example baskasinin-paketi
SET ROLE kargo_ali;
UPDATE gonderi SET durum = 'teslim' WHERE gonderi_no = 3;
RESET ROLE;
SELECT gonderi_no, kurye, durum FROM gonderi WHERE gonderi_no = 3;

-- @example devretme-hata error
SET ROLE kargo_ali;
UPDATE gonderi SET kurye = 'kargo_ayse' WHERE gonderi_no = 1;

-- @example insert-hata error
SET ROLE kargo_ali;
INSERT INTO gonderi VALUES (7, 'Kadıköy', 'kargo_ayse', 'Ahmet', 'depoda', false);

-- @example insert-kendine
SET ROLE kargo_ali;
INSERT INTO gonderi VALUES (7, 'Kadıköy', 'kargo_ali', 'Ahmet', 'depoda', false);
SELECT gonderi_no, alici FROM gonderi ORDER BY gonderi_no;
RESET ROLE;

-- @example pg-policies
SELECT policyname, permissive, roles, cmd, qual, with_check
FROM pg_policies WHERE tablename = 'gonderi';

-- ===== Permissive policies combine with OR =====

-- @example sube-politika
CREATE POLICY sube_gor ON gonderi FOR SELECT
    TO kargo_ali, kargo_ayse, kargo_can
    USING (sube = (SELECT sube FROM personel WHERE rol = current_user));
SET ROLE kargo_ali;
SELECT gonderi_no, kurye, alici FROM gonderi ORDER BY gonderi_no;
RESET ROLE;

-- @example sube-update-yok
SET ROLE kargo_ali;
UPDATE gonderi SET durum = 'teslim' WHERE gonderi_no = 3;
RESET ROLE;

-- ===== WITH CHECK =====

-- @example durum-kural
ALTER POLICY kurye_kendi ON gonderi
    WITH CHECK (kurye = current_user AND durum IN ('depoda', 'yolda', 'teslim'));
SELECT policyname, qual, with_check FROM pg_policies WHERE policyname = 'kurye_kendi';

-- @example durum-hata error
SET ROLE kargo_ali;
UPDATE gonderi SET durum = 'kayıp' WHERE gonderi_no = 1;

-- @example durum-tamam
SET ROLE kargo_ali;
UPDATE gonderi SET durum = 'teslim' WHERE gonderi_no = 1;
RESET ROLE;
SELECT gonderi_no, durum FROM gonderi WHERE gonderi_no = 1;

-- ===== Restrictive policies combine with AND =====

-- @example kisitlayici
CREATE POLICY arsiv_gizli ON gonderi AS RESTRICTIVE
    USING (NOT arsiv);
SET ROLE kargo_ali;
SELECT gonderi_no, kurye, alici FROM gonderi ORDER BY gonderi_no;
RESET ROLE;

-- @example kisitlayici-tek
SET ROLE kargo_stajyer;
SELECT count(*) AS gorunen FROM gonderi;
RESET ROLE;

-- ===== Application settings =====

-- @example uygulama-ayari
CREATE POLICY uygulama_sube ON gonderi FOR SELECT TO kargo_uygulama
    USING (sube = current_setting('kargo.sube', true));
SET ROLE kargo_uygulama;
SET kargo.sube = 'Beşiktaş';
SELECT gonderi_no, sube, alici FROM gonderi ORDER BY gonderi_no;
RESET kargo.sube;
RESET ROLE;

-- ===== Bypassing =====

-- @example bypassrls
SET ROLE kargo_yedek;
SELECT count(*) AS gorunen FROM gonderi;
RESET ROLE;

-- @example row-security-off error
SET row_security = off;
SET ROLE kargo_ali;
SELECT count(*) FROM gonderi;

-- @example yedek-off
SET row_security = off;
SET ROLE kargo_yedek;
SELECT count(*) AS gorunen FROM gonderi;
RESET ROLE;
RESET row_security;

-- ===== Leaks and table-wide commands =====

-- @example benzersiz-sizinti error
SET ROLE kargo_ali;
INSERT INTO gonderi VALUES (4, 'Kadıköy', 'kargo_ali', 'Bora', 'depoda', false);

-- @example devre-disi
ALTER TABLE gonderi DISABLE ROW LEVEL SECURITY;
SET ROLE kargo_ali;
SELECT count(*) AS gorunen FROM gonderi;
RESET ROLE;
SELECT count(*) AS politika FROM pg_policies WHERE tablename = 'gonderi';
ALTER TABLE gonderi ENABLE ROW LEVEL SECURITY;

-- @example truncate
GRANT TRUNCATE ON gonderi TO kargo_ali;
SET ROLE kargo_ali;
SELECT count(*) AS ali_goruyor FROM gonderi;
TRUNCATE gonderi;
RESET ROLE;
SELECT count(*) AS kalan FROM gonderi;

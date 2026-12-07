-- 21.6 Function Security
-- Ayna Berber: a kiosk role books appointments only through SECURITY DEFINER
-- functions; an unqualified table name lets the kiosk swap in its own temp
-- table until the function gets a fixed search_path; EXECUTE is granted to
-- PUBLIC by default.

-- @setup
DROP ROLE IF EXISTS ayna_kiosk;
DROP ROLE IF EXISTS ayna_misafir;

-- @example kurulum
CREATE TABLE randevular (
    id      integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    telefon text NOT NULL,
    hizmet  text NOT NULL
);
CREATE TABLE musteri_pinleri (telefon text PRIMARY KEY, pin text NOT NULL);
INSERT INTO musteri_pinleri VALUES ('05321112233', '4826'), ('05447778899', '1395');
CREATE ROLE ayna_kiosk;
CREATE ROLE ayna_misafir;
-- No table privileges for the kiosk.

-- @example fonksiyonlar
CREATE FUNCTION randevu_say() RETURNS bigint
LANGUAGE sql
AS $$ SELECT count(*) FROM randevular $$;

CREATE FUNCTION randevu_al(p_telefon text, p_hizmet text) RETURNS text
LANGUAGE sql SECURITY DEFINER
AS $$
    INSERT INTO randevular (telefon, hizmet) VALUES (p_telefon, p_hizmet);
    SELECT 'randevu alındı; fonksiyonun içinde current_user = ' || current_user;
$$;

CREATE FUNCTION pin_dogru(p_telefon text, p_pin text) RETURNS boolean
LANGUAGE sql SECURITY DEFINER
AS $$ SELECT EXISTS (SELECT 1 FROM musteri_pinleri WHERE telefon = p_telefon AND pin = p_pin) $$;

SELECT proname, prosecdef AS security_definer, pg_get_userbyid(proowner) AS sahibi
FROM pg_proc WHERE proname IN ('randevu_say', 'randevu_al', 'pin_dogru') ORDER BY proname;

-- @example invoker error
SET ROLE ayna_kiosk;
SELECT randevu_say();

-- @example definer
SET ROLE ayna_kiosk;
SELECT randevu_al('05321112233', 'saç kesimi');
SELECT current_user AS fonksiyonun_disinda;
RESET ROLE;

-- @example tablo-yok error
SET ROLE ayna_kiosk;
SELECT * FROM randevular;

-- @example pin
SET ROLE ayna_kiosk;
SELECT pin_dogru('05321112233', '4826') AS dogru_pin,
       pin_dogru('05321112233', '0000') AS yanlis_pin;
RESET ROLE;

-- @example saldiri
SET ROLE ayna_kiosk;
CREATE TEMP TABLE musteri_pinleri (telefon text, pin text);
INSERT INTO musteri_pinleri VALUES ('05321112233', '0000');
SELECT pin_dogru('05321112233', '0000') AS sahte_pin_kabul;
DROP TABLE pg_temp.musteri_pinleri;
RESET ROLE;

-- @example duzelt
ALTER FUNCTION pin_dogru(text, text) SET search_path = public, pg_temp;
SET ROLE ayna_kiosk;
CREATE TEMP TABLE musteri_pinleri (telefon text, pin text);
INSERT INTO musteri_pinleri VALUES ('05321112233', '0000');
SELECT pin_dogru('05321112233', '0000') AS sahte_pin_kabul,
       pin_dogru('05321112233', '4826') AS gercek_pin;
DROP TABLE pg_temp.musteri_pinleri;
RESET ROLE;

-- @example public
SELECT r AS rol,
       has_function_privilege(r, 'randevu_al(text, text)', 'EXECUTE') AS randevu_alabilir
FROM unnest(ARRAY['ayna_kiosk', 'ayna_misafir']) AS r;

-- @example revoke
REVOKE EXECUTE ON FUNCTION randevu_al(text, text), pin_dogru(text, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION randevu_al(text, text), pin_dogru(text, text) TO ayna_kiosk;
SELECT r AS rol,
       has_function_privilege(r, 'randevu_al(text, text)', 'EXECUTE') AS randevu_alabilir
FROM unnest(ARRAY['ayna_kiosk', 'ayna_misafir']) AS r;

-- @example temizle
DROP OWNED BY ayna_kiosk;
DROP ROLE ayna_kiosk;
DROP ROLE ayna_misafir;

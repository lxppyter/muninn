-- 38.5 A Database Login Event Trigger Example
-- Kitapçı: a login trigger logs every connection and refuses the intern
-- role. New connections are opened with dblink so the trigger fires.
-- Recovery: connect with event_triggers=off.

-- @setup
DROP ROLE IF EXISTS kitapci_kasa;
DROP ROLE IF EXISTS kitapci_stajyer;

-- @example kurulum
CREATE EXTENSION dblink;
CREATE ROLE kitapci_kasa LOGIN;
CREATE ROLE kitapci_stajyer LOGIN;
CREATE TABLE giris_kaydi (sira int GENERATED ALWAYS AS IDENTITY, kullanici text NOT NULL);
GRANT INSERT ON giris_kaydi TO PUBLIC;

-- @example tetik
CREATE FUNCTION giris_kontrol() RETURNS event_trigger
LANGUAGE plpgsql SECURITY DEFINER
AS $$
BEGIN
  IF session_user = 'kitapci_stajyer' THEN
    RAISE EXCEPTION 'Stajyer hesabıyla giriş kapalı';
  END IF;

  -- Never write on a standby: it would make the server inaccessible.
  IF pg_is_in_recovery() THEN
    RETURN;
  END IF;

  INSERT INTO public.giris_kaydi (kullanici) VALUES (session_user);
END
$$;

CREATE EVENT TRIGGER giris_kontrol ON login EXECUTE FUNCTION giris_kontrol();
ALTER EVENT TRIGGER giris_kontrol ENABLE ALWAYS;

-- @example kasa
SELECT dblink_connect('kasa', format('dbname=%s user=kitapci_kasa', current_database()));
SELECT dblink_disconnect('kasa');

SELECT kullanici FROM giris_kaydi ORDER BY sira;

-- @example stajyer error
SELECT dblink_connect('stajyer', format('dbname=%s user=kitapci_stajyer', current_database()));

-- @example kurtarma
SELECT dblink_connect('acil',
  format('dbname=%s user=postgres options=-cevent_triggers=off', current_database()));
SELECT * FROM dblink('acil', 'SELECT current_setting(''event_triggers'')') AS t(event_triggers text);
SELECT dblink_exec('acil', 'ALTER EVENT TRIGGER giris_kontrol DISABLE');
SELECT dblink_disconnect('acil');

SELECT evtname AS ad, evtevent AS olay, evtenabled AS durum FROM pg_event_trigger;

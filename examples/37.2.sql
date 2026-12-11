-- 37.2 Visibility of Data Changes
-- Otel: while a three-row INSERT runs, triggers count the rows of the same
-- table. What each kind of trigger sees, and a STABLE trigger function.

-- @example kurulum
CREATE TABLE rezervasyonlar (id int PRIMARY KEY, misafir text NOT NULL);
CREATE TABLE gorulen (
  sira    int GENERATED ALWAYS AS IDENTITY,
  tetik   text NOT NULL,
  satir   int,
  tabloda bigint NOT NULL
);

CREATE FUNCTION say() RETURNS trigger
LANGUAGE plpgsql VOLATILE
AS $$
BEGIN
  INSERT INTO gorulen (tetik, satir, tabloda)
  VALUES (TG_NAME, CASE WHEN TG_LEVEL = 'ROW' THEN NEW.id END,
          (SELECT count(*) FROM rezervasyonlar));
  RETURN NEW;
END
$$;

-- @example gorunurluk
CREATE TRIGGER t1_before_komut BEFORE INSERT ON rezervasyonlar FOR EACH STATEMENT EXECUTE FUNCTION say();
CREATE TRIGGER t2_before_satir BEFORE INSERT ON rezervasyonlar FOR EACH ROW       EXECUTE FUNCTION say();
CREATE TRIGGER t3_after_satir  AFTER  INSERT ON rezervasyonlar FOR EACH ROW       EXECUTE FUNCTION say();
CREATE TRIGGER t4_after_komut  AFTER  INSERT ON rezervasyonlar FOR EACH STATEMENT EXECUTE FUNCTION say();

INSERT INTO rezervasyonlar VALUES (1, 'Ayşe'), (2, 'Mehmet'), (3, 'Zeynep');

SELECT tetik, satir, tabloda FROM gorulen ORDER BY sira;

-- @example stable
CREATE TABLE odalar (no int PRIMARY KEY, v_gordu bigint, s_gordu bigint);

CREATE FUNCTION oda_say_v() RETURNS trigger LANGUAGE plpgsql VOLATILE
AS $f$ BEGIN NEW.v_gordu := (SELECT count(*) FROM odalar); RETURN NEW; END $f$;
CREATE FUNCTION oda_say_s() RETURNS trigger LANGUAGE plpgsql STABLE
AS $f$ BEGIN NEW.s_gordu := (SELECT count(*) FROM odalar); RETURN NEW; END $f$;

CREATE TRIGGER v_say BEFORE INSERT ON odalar FOR EACH ROW EXECUTE FUNCTION oda_say_v();
CREATE TRIGGER s_say BEFORE INSERT ON odalar FOR EACH ROW EXECUTE FUNCTION oda_say_s();

INSERT INTO odalar (no) VALUES (101), (102), (103);
SELECT no, v_gordu AS volatile_gordu, s_gordu AS stable_gordu FROM odalar ORDER BY no;

-- 13.5 Serialization Failure Handling
-- Martı Otel: at most 2 bookings for the 15 July "early bird" offer. Two
-- booking channels (dblink sessions) work in SERIALIZABLE. The helper
-- function dene() runs a command in a channel and returns the SQLSTATE
-- instead of raising, so we can read the error code.

-- @example kurulum
CREATE EXTENSION dblink;
CREATE TABLE kampanya_rezervasyon (id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY, misafir text NOT NULL);
INSERT INTO kampanya_rezervasyon (misafir) VALUES ('Ayla');
CREATE TABLE odalar (id int PRIMARY KEY, fiyat numeric(8,2) NOT NULL);
INSERT INTO odalar VALUES (101, 4000);
CREATE FUNCTION dene(baglanti text, komut text) RETURNS text
LANGUAGE plpgsql AS $$
BEGIN
  PERFORM dblink_exec(baglanti, komut);
  RETURN 'başarılı';
EXCEPTION WHEN OTHERS THEN
  RETURN SQLSTATE || ': ' || SQLERRM;
END $$;
SELECT dblink_connect('mobil', format('dbname=%s', current_database()));
SELECT dblink_connect('web',   format('dbname=%s', current_database()));
SELECT count(*) AS mevcut FROM kampanya_rezervasyon;

-- @example ser-1
SELECT dblink_exec('mobil', 'BEGIN ISOLATION LEVEL SERIALIZABLE');
SELECT dblink_exec('web',   'BEGIN ISOLATION LEVEL SERIALIZABLE');
SELECT * FROM dblink('mobil', 'SELECT count(*) FROM kampanya_rezervasyon') AS t(mobil_saydi bigint);
SELECT * FROM dblink('web',   'SELECT count(*) FROM kampanya_rezervasyon') AS t(web_saydi bigint);
SELECT dblink_exec('mobil', 'INSERT INTO kampanya_rezervasyon (misafir) VALUES (''Mert'')');
SELECT dblink_exec('web',   'INSERT INTO kampanya_rezervasyon (misafir) VALUES (''Selin'')');
SELECT dene('mobil', 'COMMIT') AS mobil_commit;

-- @example ser-2
SELECT dene('web', 'COMMIT') AS web_commit;

-- @example tekrar
SELECT dblink_exec('web', 'BEGIN ISOLATION LEVEL SERIALIZABLE');
SELECT * FROM dblink('web', 'SELECT count(*) FROM kampanya_rezervasyon') AS t(web_yeniden_saydi bigint);
SELECT dblink_exec('web', 'ROLLBACK');
SELECT misafir FROM kampanya_rezervasyon ORDER BY id;

-- @example iptal-1
SELECT dblink_exec('mobil', 'BEGIN ISOLATION LEVEL REPEATABLE READ');
SELECT * FROM dblink('mobil', 'SELECT fiyat FROM odalar WHERE id = 101') AS t(mobil_okudu numeric);

-- @example iptal-2
UPDATE odalar SET fiyat = 4500 WHERE id = 101;

-- @example iptal-3
SELECT dene('mobil', 'UPDATE odalar SET fiyat = fiyat * 0.9 WHERE id = 101') AS birinci;
SELECT dene('mobil', 'UPDATE odalar SET fiyat = fiyat * 0.9 WHERE id = 101') AS ayni_islemde_tekrar;
SELECT dene('mobil', 'ROLLBACK') AS geri_al;

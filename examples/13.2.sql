-- 13.2 Transaction Isolation
-- Cüzdan: a statement report, a mobile app and a web app work on the same
-- accounts at the same time. Second sessions are opened with dblink; the
-- main session plays "the other user".

-- @example kurulum
CREATE EXTENSION dblink;
CREATE TABLE hesaplar (id int PRIMARY KEY, sahip text NOT NULL, bakiye numeric(10,2) NOT NULL);
INSERT INTO hesaplar VALUES (1, 'Ayla', 1000);
CREATE TABLE ortak (id int PRIMARY KEY, sahip text NOT NULL, bakiye numeric(10,2) NOT NULL);
INSERT INTO ortak VALUES (1, 'Ayla', 100), (2, 'Mert', 100);
SELECT dblink_connect('rapor', format('dbname=%s', current_database()));
SELECT dblink_connect('mobil', format('dbname=%s', current_database()));
SELECT dblink_connect('web',   format('dbname=%s', current_database()));
SELECT current_setting('transaction_isolation') AS varsayilan;

-- @example rc-1
SELECT dblink_exec('rapor', 'BEGIN');
SELECT * FROM dblink('rapor', 'SELECT bakiye FROM hesaplar WHERE id = 1') AS t(ilk_okuma numeric);

-- @example rc-2
UPDATE hesaplar SET bakiye = bakiye - 300 WHERE id = 1;

-- @example rc-3
SELECT * FROM dblink('rapor', 'SELECT bakiye FROM hesaplar WHERE id = 1') AS t(ikinci_okuma numeric);
SELECT dblink_exec('rapor', 'COMMIT');

-- @example rr-1
SELECT dblink_exec('rapor', 'BEGIN ISOLATION LEVEL REPEATABLE READ');
SELECT * FROM dblink('rapor', 'SELECT bakiye FROM hesaplar WHERE id = 1') AS t(ilk_okuma numeric);

-- @example rr-2
UPDATE hesaplar SET bakiye = bakiye - 200 WHERE id = 1;

-- @example rr-3
SELECT * FROM dblink('rapor', 'SELECT bakiye FROM hesaplar WHERE id = 1') AS t(ikinci_okuma numeric);
SELECT dblink_exec('rapor', 'COMMIT');
SELECT bakiye AS gercek_bakiye FROM hesaplar WHERE id = 1;

-- @example kayip-1
SELECT dblink_exec('mobil', 'BEGIN');
SELECT * FROM dblink('mobil', 'SELECT bakiye FROM hesaplar WHERE id = 1') AS t(mobil_okudu numeric);

-- @example kayip-2
UPDATE hesaplar SET bakiye = bakiye + 100 WHERE id = 1;
SELECT bakiye AS para_yatirildi FROM hesaplar WHERE id = 1;

-- @example kayip-3
SELECT dblink_exec('mobil', 'UPDATE hesaplar SET bakiye = 450 WHERE id = 1');
SELECT dblink_exec('mobil', 'COMMIT');
SELECT bakiye AS son_bakiye FROM hesaplar WHERE id = 1;

-- @example rr-kayip-1
SELECT dblink_exec('mobil', 'BEGIN ISOLATION LEVEL REPEATABLE READ');
SELECT * FROM dblink('mobil', 'SELECT bakiye FROM hesaplar WHERE id = 1') AS t(mobil_okudu numeric);

-- @example rr-kayip-2
UPDATE hesaplar SET bakiye = bakiye + 100 WHERE id = 1;
SELECT bakiye AS para_yatirildi FROM hesaplar WHERE id = 1;

-- @example rr-kayip-3 error
SELECT dblink_exec('mobil', 'UPDATE hesaplar SET bakiye = 400 WHERE id = 1');

-- @example rr-kayip-4
SELECT dblink_exec('mobil', 'ROLLBACK');
SELECT bakiye AS son_bakiye FROM hesaplar WHERE id = 1;

-- @example skew-rr
SELECT dblink_exec('mobil', 'BEGIN ISOLATION LEVEL REPEATABLE READ');
SELECT dblink_exec('web',   'BEGIN ISOLATION LEVEL REPEATABLE READ');
SELECT * FROM dblink('mobil', 'SELECT sum(bakiye) FROM ortak') AS t(mobil_toplam numeric);
SELECT * FROM dblink('web',   'SELECT sum(bakiye) FROM ortak') AS t(web_toplam numeric);
SELECT dblink_exec('mobil', 'UPDATE ortak SET bakiye = bakiye - 150 WHERE id = 1');
SELECT dblink_exec('web',   'UPDATE ortak SET bakiye = bakiye - 150 WHERE id = 2');
SELECT dblink_exec('mobil', 'COMMIT');
SELECT dblink_exec('web',   'COMMIT');
SELECT sahip, bakiye FROM ortak ORDER BY id;
SELECT sum(bakiye) AS toplam FROM ortak;

-- @example skew-sifirla
UPDATE ortak SET bakiye = 100;
SELECT sahip, bakiye FROM ortak ORDER BY id;

-- @example skew-ser-1
SELECT dblink_exec('mobil', 'BEGIN ISOLATION LEVEL SERIALIZABLE');
SELECT dblink_exec('web',   'BEGIN ISOLATION LEVEL SERIALIZABLE');
SELECT * FROM dblink('mobil', 'SELECT sum(bakiye) FROM ortak') AS t(mobil_toplam numeric);
SELECT * FROM dblink('web',   'SELECT sum(bakiye) FROM ortak') AS t(web_toplam numeric);
SELECT dblink_exec('mobil', 'UPDATE ortak SET bakiye = bakiye - 150 WHERE id = 1');
SELECT dblink_exec('web',   'UPDATE ortak SET bakiye = bakiye - 150 WHERE id = 2');
SELECT dblink_exec('mobil', 'COMMIT');

-- @example skew-ser-2 error
SELECT dblink_exec('web', 'COMMIT');

-- @example skew-ser-3
SELECT sahip, bakiye FROM ortak ORDER BY id;

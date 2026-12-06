-- 13.1 Introduction (Concurrency Control)
-- Martı Otel: the revenue manager raises room prices inside a transaction
-- that is still open, while the reception keeps reading prices and another
-- clerk tries to change the same room. A second session is opened with dblink.

-- @example kurulum
CREATE EXTENSION dblink;
CREATE EXTENSION pageinspect;
CREATE TABLE odalar (
  id    int PRIMARY KEY,
  tip   text NOT NULL,
  fiyat numeric(8,2) NOT NULL
) WITH (autovacuum_enabled = false);
INSERT INTO odalar VALUES (101, 'Deniz manzaralı', 4000), (102, 'Bahçe manzaralı', 3000);
SELECT * FROM odalar ORDER BY id;

-- @example mudur
SELECT dblink_connect('mudur',
         format('dbname=%s application_name=gelir_muduru', current_database()));
SELECT dblink_exec('mudur', 'BEGIN');
SELECT dblink_exec('mudur', 'UPDATE odalar SET fiyat = 4800 WHERE id = 101');
SELECT * FROM dblink('mudur', 'SELECT id, fiyat FROM odalar ORDER BY id')
  AS t(id int, fiyat numeric) ;

-- @example resepsiyon
SELECT id, fiyat FROM odalar ORDER BY id;

-- @example ayni-satir error
SET lock_timeout = '500ms';
UPDATE odalar SET fiyat = 4100 WHERE id = 101;

-- @example baska-satir
SET lock_timeout = '500ms';
UPDATE odalar SET fiyat = 3200 WHERE id = 102;
RESET lock_timeout;
SELECT id, fiyat FROM odalar ORDER BY id;

-- @example kim-bekliyor
SELECT application_name AS uygulama, state AS durum, left(query, 45) AS son_sorgu
FROM pg_stat_activity
WHERE application_name = 'gelir_muduru';

-- @example commit
SELECT dblink_exec('mudur', 'COMMIT');
SELECT id, fiyat FROM odalar ORDER BY id;

-- @example surumler
SELECT lp AS satir_yeri,
       t_ctid AS guncel_surum,
       CASE WHEN t_xmax = 0 THEN 'güncel' ELSE 'eski' END AS durum
FROM heap_page_items(get_raw_page('odalar', 0))
ORDER BY lp;

-- @example ctid
SELECT ctid, id, fiyat FROM odalar ORDER BY id;

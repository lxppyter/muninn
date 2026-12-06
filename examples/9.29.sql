-- 9.29 System Administration Functions
-- Cüzdan: a nightly report job holds a lock and blocks a balance update;
-- the DBA finds and ends it, checks table sizes and makes sure the interest
-- job never runs twice. A second session is opened with dblink.

-- @example kurulum
CREATE EXTENSION dblink;
CREATE TABLE hesaplar (id int PRIMARY KEY, sahip text NOT NULL, bakiye numeric(12,2) NOT NULL);
INSERT INTO hesaplar
SELECT g, 'Müşteri ' || g, 1000
FROM generate_series(1, 100000) AS g;
SELECT count(*) AS hesap FROM hesaplar;

-- @example rapor
SELECT dblink_connect('rapor',
         format('dbname=%s application_name=gece_raporu', current_database()));
SELECT dblink_exec('rapor', 'BEGIN');
SELECT dblink_exec('rapor', 'LOCK TABLE hesaplar IN SHARE MODE');
SELECT 'rapor oturumu tabloyu kilitledi' AS durum;

-- @example bekleme error
SET lock_timeout = '1s';
UPDATE hesaplar SET bakiye = bakiye - 250 WHERE id = 42;

-- @example kim
SELECT application_name, state, query,
       now() - xact_start > interval '0' AS islem_acik
FROM pg_stat_activity
WHERE application_name = 'gece_raporu';

-- @example kilitler
SELECT a.application_name, l.mode, l.granted
FROM pg_locks AS l
JOIN pg_stat_activity AS a USING (pid)
WHERE l.relation = 'hesaplar'::regclass;

-- @example kendi-iptal error
SELECT pg_cancel_backend(pg_backend_pid()), pg_sleep(5);

-- @example sonlandir
SELECT pg_terminate_backend(pid, 5000) AS sonlandirildi
FROM pg_stat_activity
WHERE application_name = 'gece_raporu';

-- @example sonra
RESET lock_timeout;
UPDATE hesaplar SET bakiye = bakiye - 250 WHERE id = 42 RETURNING id, bakiye;

-- @example boyut
CREATE INDEX hesaplar_sahip_idx ON hesaplar (sahip);
SELECT pg_size_pretty(pg_relation_size('hesaplar'))       AS tablo,
       pg_size_pretty(pg_indexes_size('hesaplar'))        AS indeksler,
       pg_size_pretty(pg_total_relation_size('hesaplar')) AS toplam;

-- @example en-buyuk
SELECT c.relname, c.relkind,
       pg_size_pretty(pg_total_relation_size(c.oid)) AS boyut
FROM pg_class AS c
JOIN pg_namespace AS n ON n.oid = c.relnamespace
WHERE n.nspname = 'public' AND c.relkind IN ('r', 'i')
ORDER BY pg_total_relation_size(c.oid) DESC
LIMIT 5;

-- @example ayar
SELECT set_config('work_mem', '64MB', false) AS yeni,
       current_setting('work_mem')            AS simdi;

-- @example danisma-kilidi
SELECT dblink_connect('faiz2', format('dbname=%s', current_database()));
SELECT pg_try_advisory_lock(2026) AS ilk_is_aldi;
SELECT * FROM dblink('faiz2', 'SELECT pg_try_advisory_lock(2026)') AS t(ikinci_is_aldi boolean);
SELECT pg_advisory_unlock(2026) AS birakildi;
SELECT * FROM dblink('faiz2', 'SELECT pg_try_advisory_lock(2026)') AS t(simdi_aldi boolean);

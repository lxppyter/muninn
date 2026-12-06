-- 13.3 Explicit Locking
-- Hızlı Kargo: a long report, a schema migration, couriers picking jobs
-- from a queue and two couriers updating the same shipments. Other sessions
-- are opened with dblink; the main session never writes while they wait.

-- @example kurulum
CREATE EXTENSION dblink;
CREATE TABLE gonderiler (id int PRIMARY KEY, durum text NOT NULL, kurye text);
INSERT INTO gonderiler SELECT g, 'bekliyor', NULL FROM generate_series(1, 5) AS g;
SELECT dblink_connect('rapor',  format('dbname=%s application_name=rapor', current_database()));
SELECT dblink_connect('goc',    format('dbname=%s application_name=goc', current_database()));
SELECT dblink_connect('kurye1', format('dbname=%s application_name=kurye1', current_database()));
SELECT dblink_connect('kurye2', format('dbname=%s application_name=kurye2', current_database()));
SELECT count(*) AS gonderi FROM gonderiler;

-- @example kuyruk-1
SELECT dblink_exec('rapor', 'BEGIN');
SELECT * FROM dblink('rapor', 'SELECT count(*) FROM gonderiler') AS t(rapor_okudu bigint);

-- @example kuyruk-2
SELECT dblink_send_query('goc', 'ALTER TABLE gonderiler ADD COLUMN teslim_notu text') AS gonderildi;
SELECT pg_sleep(0.3);

-- @example kuyruk-3
SELECT a.application_name AS oturum, a.wait_event_type AS bekleme,
       (SELECT array_agg(b.application_name) FROM pg_stat_activity b
        WHERE b.pid = ANY (pg_blocking_pids(a.pid))) AS engelleyen,
       left(a.query, 40) AS sorgu
FROM pg_stat_activity a
WHERE a.application_name IN ('rapor', 'goc')
ORDER BY a.application_name;

-- @example kuyruk-kilitler
SELECT a.application_name AS oturum, l.mode AS kilit, l.granted AS verildi
FROM pg_locks l JOIN pg_stat_activity a ON a.pid = l.pid
WHERE l.relation = 'gonderiler'::regclass
ORDER BY a.application_name, l.mode;

-- @example kuyruk-4 error
SET lock_timeout = '500ms';
SELECT count(*) FROM gonderiler;

-- @example kuyruk-5
SELECT dblink_exec('rapor', 'COMMIT');
SELECT * FROM dblink_get_result('goc') AS t(goc_sonucu text);
SELECT * FROM dblink_get_result('goc') AS t(bitti text);  -- empty: the async call is finished
SELECT count(*) AS simdi_okunabildi FROM gonderiler;

-- @example zaman-asimi-1
SELECT dblink_exec('rapor', 'BEGIN');
SELECT * FROM dblink('rapor', 'SELECT count(*) FROM gonderiler') AS t(rapor_okudu bigint);
SELECT dblink_exec('goc', 'SET lock_timeout = ''500ms''');

-- @example zaman-asimi-2 error
SELECT dblink_exec('goc', 'ALTER TABLE gonderiler ADD COLUMN agirlik numeric');

-- @example zaman-asimi-3
SELECT dblink_exec('rapor', 'COMMIT');

-- @example skip-locked
SELECT dblink_exec('kurye1', 'BEGIN');
SELECT dblink_exec('kurye2', 'BEGIN');
SELECT * FROM dblink('kurye1',
  'SELECT id FROM gonderiler WHERE durum = ''bekliyor'' ORDER BY id LIMIT 1 FOR UPDATE SKIP LOCKED')
  AS t(kurye1_aldi int);
SELECT * FROM dblink('kurye2',
  'SELECT id FROM gonderiler WHERE durum = ''bekliyor'' ORDER BY id LIMIT 1 FOR UPDATE SKIP LOCKED')
  AS t(kurye2_aldi int);

-- @example nowait error
SELECT id FROM gonderiler WHERE id = 1 FOR UPDATE NOWAIT;

-- @example skip-locked-bitir
SELECT dblink_exec('kurye1', 'UPDATE gonderiler SET durum = ''yolda'', kurye = ''kurye1'' WHERE id = 1');
SELECT dblink_exec('kurye2', 'UPDATE gonderiler SET durum = ''yolda'', kurye = ''kurye2'' WHERE id = 2');
SELECT dblink_exec('kurye1', 'COMMIT');
SELECT dblink_exec('kurye2', 'COMMIT');
SELECT id, durum, kurye FROM gonderiler ORDER BY id;

-- @example deadlock-1
SELECT dblink_exec('kurye1', 'BEGIN');
SELECT dblink_exec('kurye2', 'BEGIN');
SELECT dblink_exec('kurye1', 'UPDATE gonderiler SET durum = ''teslim'' WHERE id = 3');
SELECT dblink_exec('kurye2', 'UPDATE gonderiler SET durum = ''teslim'' WHERE id = 4');
SELECT dblink_send_query('kurye1', 'UPDATE gonderiler SET durum = ''teslim'' WHERE id = 4') AS kurye1_bekliyor;
SELECT pg_sleep(0.2);
SELECT dblink_exec('kurye2', 'UPDATE gonderiler SET durum = ''teslim'' WHERE id = 3') AS kurye2;

-- @example deadlock-2 error
SELECT * FROM dblink_get_result('kurye1') AS t(sonuc text);

-- @example deadlock-3
SELECT * FROM dblink_get_result('kurye1') AS t(bitti text);  -- empty: the async call is finished
SELECT dblink_exec('kurye1', 'ROLLBACK');
SELECT dblink_exec('kurye2', 'COMMIT');
SELECT id, durum FROM gonderiler WHERE id IN (3, 4) ORDER BY id;

-- 13.4 Data Consistency Checks at the Application Level
-- Patili Veteriner: a vet may do at most 3 surgeries a day, and two
-- appointments of the same vet must not overlap. Two receptionists book at
-- the same moment (dblink sessions); the main session only reads.

-- @example kurulum
SET TIME ZONE 'Europe/Istanbul';
CREATE EXTENSION dblink;
CREATE EXTENSION btree_gist;
CREATE TABLE veterinerler (id int PRIMARY KEY, ad text NOT NULL);
INSERT INTO veterinerler VALUES (1, 'Dr. Deniz');
CREATE TABLE ameliyatlar (
  id           int GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  veteriner_id int NOT NULL REFERENCES veterinerler,
  gun          date NOT NULL,
  hasta        text NOT NULL
);
INSERT INTO ameliyatlar (veteriner_id, gun, hasta)
VALUES (1, '2026-03-02', 'Pamuk'), (1, '2026-03-02', 'Duman');
SELECT dblink_connect('resepsiyon1', format('dbname=%s application_name=resepsiyon1', current_database()));
SELECT dblink_connect('resepsiyon2', format('dbname=%s application_name=resepsiyon2', current_database()));
SELECT count(*) AS mevcut_ameliyat FROM ameliyatlar;

-- @example yaris-1
SELECT dblink_exec('resepsiyon1', 'BEGIN');
SELECT dblink_exec('resepsiyon2', 'BEGIN');
SELECT * FROM dblink('resepsiyon1',
  'SELECT count(*) FROM ameliyatlar WHERE veteriner_id = 1 AND gun = ''2026-03-02''') AS t(r1_saydi bigint);
SELECT * FROM dblink('resepsiyon2',
  'SELECT count(*) FROM ameliyatlar WHERE veteriner_id = 1 AND gun = ''2026-03-02''') AS t(r2_saydi bigint);

-- @example yaris-2
SELECT dblink_exec('resepsiyon1', 'INSERT INTO ameliyatlar (veteriner_id, gun, hasta) VALUES (1, ''2026-03-02'', ''Zeytin'')');
SELECT dblink_exec('resepsiyon2', 'INSERT INTO ameliyatlar (veteriner_id, gun, hasta) VALUES (1, ''2026-03-02'', ''Paşa'')');
SELECT dblink_exec('resepsiyon1', 'COMMIT');
SELECT dblink_exec('resepsiyon2', 'COMMIT');
SELECT hasta FROM ameliyatlar WHERE veteriner_id = 1 AND gun = '2026-03-02' ORDER BY id;

-- @example temizle
DELETE FROM ameliyatlar WHERE hasta IN ('Zeytin', 'Paşa');
SELECT count(*) AS ameliyat FROM ameliyatlar;

-- @example kilit-1
SELECT dblink_exec('resepsiyon1', 'BEGIN');
SELECT * FROM dblink('resepsiyon1',
  'SELECT id FROM veterinerler WHERE id = 1 FOR UPDATE') AS t(r1_kilitledi int);
SELECT * FROM dblink('resepsiyon1',
  'SELECT count(*) FROM ameliyatlar WHERE veteriner_id = 1 AND gun = ''2026-03-02''') AS t(r1_saydi bigint);
SELECT dblink_exec('resepsiyon1', 'INSERT INTO ameliyatlar (veteriner_id, gun, hasta) VALUES (1, ''2026-03-02'', ''Zeytin'')');
SELECT dblink_exec('resepsiyon2', 'BEGIN');
SELECT dblink_send_query('resepsiyon2', 'SELECT id FROM veterinerler WHERE id = 1 FOR UPDATE') AS r2_istedi;
SELECT pg_sleep(0.2);
SELECT application_name AS oturum, wait_event_type AS bekleme
FROM pg_stat_activity WHERE application_name LIKE 'resepsiyon%' ORDER BY 1;

-- @example kilit-2
SELECT dblink_exec('resepsiyon1', 'COMMIT');
SELECT * FROM dblink_get_result('resepsiyon2') AS t(r2_kilitledi int);
SELECT * FROM dblink_get_result('resepsiyon2') AS t(bitti int);  -- empty: the async call is finished
SELECT * FROM dblink('resepsiyon2',
  'SELECT count(*) FROM ameliyatlar WHERE veteriner_id = 1 AND gun = ''2026-03-02''') AS t(r2_saydi bigint);
SELECT dblink_exec('resepsiyon2', 'ROLLBACK');
SELECT hasta FROM ameliyatlar WHERE veteriner_id = 1 AND gun = '2026-03-02' ORDER BY id;

-- @example dislama
CREATE TABLE randevular (
  id           int GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  veteriner_id int NOT NULL,
  zaman        tstzrange NOT NULL,
  EXCLUDE USING gist (veteriner_id WITH =, zaman WITH &&)
);
INSERT INTO randevular (veteriner_id, zaman)
VALUES (1, '[2026-03-02 10:00+03, 2026-03-02 10:30+03)'),
       (1, '[2026-03-02 10:30+03, 2026-03-02 11:00+03)');
SELECT count(*) AS randevu FROM randevular;

-- @example dislama-hata error
INSERT INTO randevular (veteriner_id, zaman)
VALUES (1, '[2026-03-02 10:15+03, 2026-03-02 10:45+03)');

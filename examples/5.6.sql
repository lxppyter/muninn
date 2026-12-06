-- 5.6 System Columns
-- Hızlı Kargo: shipments change status all day; every change leaves traces
-- in the system columns.

-- ===== Reserved names =====

-- @example ad-yasak error
CREATE TABLE deneme (ctid text);

-- @example ad-tirnak error
CREATE TABLE deneme ("xmin" integer);

-- ===== Hidden columns =====

-- @example kurulum
CREATE TABLE gonderi (
    takip_no  text PRIMARY KEY,
    alici     text NOT NULL,
    durum     text NOT NULL DEFAULT 'kabul edildi'
);
INSERT INTO gonderi (takip_no, alici) VALUES
    ('HK-1001', 'Elif'),
    ('HK-1002', 'Kerem'),
    ('HK-1003', 'Deniz');
SELECT * FROM gonderi ORDER BY takip_no;

-- @example gorunur
SELECT tableoid, xmin, cmin, xmax, cmax, ctid, takip_no
FROM gonderi
ORDER BY takip_no;

-- @example boyut
SELECT pg_column_size(xmin) AS xmin_bayt,
       pg_column_size(cmin) AS cmin_bayt,
       pg_column_size(ctid) AS ctid_bayt
FROM gonderi
LIMIT 1;

-- ===== tableoid =====

-- @example tableoid-ad
SELECT g.tableoid, c.relname AS tablo, g.takip_no
FROM gonderi g
JOIN pg_class c ON c.oid = g.tableoid
ORDER BY g.takip_no;

-- @example bolum-kurulum
CREATE TABLE sube_gonderi (
    takip_no  text,
    bolge     text,
    alici     text
) PARTITION BY LIST (bolge);
CREATE TABLE sube_gonderi_marmara PARTITION OF sube_gonderi FOR VALUES IN ('Marmara');
CREATE TABLE sube_gonderi_ege     PARTITION OF sube_gonderi FOR VALUES IN ('Ege');
INSERT INTO sube_gonderi VALUES
    ('HK-2001', 'Ege', 'Selin'),
    ('HK-2002', 'Marmara', 'Arda'),
    ('HK-2003', 'Ege', 'Can');
SELECT * FROM sube_gonderi ORDER BY takip_no;

-- @example bolum-tableoid
SELECT tableoid::regclass AS nerede, takip_no, bolge
FROM sube_gonderi
ORDER BY takip_no;

-- @example bolum-sayim
SELECT tableoid::regclass AS tablo, count(*) AS gonderi_sayisi
FROM sube_gonderi
GROUP BY tableoid
ORDER BY tablo;

-- ===== xmin: who inserted this version =====

-- @example xmin-islem
INSERT INTO gonderi (takip_no, alici) VALUES ('HK-1004', 'Mert')
RETURNING takip_no,
          xmin,
          pg_current_xact_id() AS bu_islem,
          xmin::text = pg_current_xact_id()::text AS ayni_mi;

-- @example guncelleme-oncesi
SELECT ctid, xmin, takip_no, durum FROM gonderi ORDER BY takip_no;

-- @example guncelleme
UPDATE gonderi SET durum = 'yolda' WHERE takip_no = 'HK-1002';
SELECT ctid, xmin, takip_no, durum FROM gonderi ORDER BY takip_no;

-- @example ctid-ile-ara
SELECT ctid, takip_no, durum FROM gonderi WHERE ctid = '(0,5)';

-- @example ctid-plan
EXPLAIN (COSTS OFF)
SELECT * FROM gonderi WHERE ctid = '(0,5)';

-- ===== ctid moves =====

-- @example vacuum-full
VACUUM FULL gonderi;

-- @example vacuum-sonrasi
SELECT ctid, takip_no, durum FROM gonderi ORDER BY ctid;

-- @example eski-ctid
SELECT ctid, takip_no, durum FROM gonderi WHERE ctid = '(0,2)';

-- @example repack
UPDATE gonderi SET durum = 'şubede' WHERE takip_no = 'HK-1001';
SELECT ctid, takip_no FROM gonderi WHERE takip_no = 'HK-1001';

-- @example repack-calistir
REPACK gonderi;

-- @example repack-sonrasi
SELECT ctid, takip_no FROM gonderi ORDER BY ctid;

-- ===== xmax =====

-- @example xmax-sifir
SELECT takip_no, xmax FROM gonderi ORDER BY takip_no;

-- @example xmax-geri-alinan
BEGIN;
DELETE FROM gonderi WHERE takip_no = 'HK-1003';
ROLLBACK;
SELECT takip_no, xmax, xmax <> '0' AS sifir_degil FROM gonderi ORDER BY takip_no;

-- @example xmax-kilit
BEGIN;
SELECT takip_no FROM gonderi WHERE takip_no = 'HK-1004' FOR UPDATE;
COMMIT;
SELECT takip_no, xmax <> '0' AS sifir_degil FROM gonderi ORDER BY takip_no;

-- ===== cmin / cmax =====

-- @example cmin-kurulum
CREATE TABLE hareket (
    takip_no  text,
    olay      text
);

-- @example cmin
INSERT INTO hareket VALUES ('HK-1001', 'kabul edildi');
INSERT INTO hareket VALUES ('HK-1001', 'transfer merkezinde');
INSERT INTO hareket VALUES ('HK-1001', 'dağıtımda');
SELECT olay, xmin, cmin, cmax FROM hareket;

-- @example cmin-sirala error
SELECT olay, cmin FROM hareket ORDER BY cmin;

-- @example xmin-sirala error
SELECT olay, xmin FROM hareket ORDER BY xmin;

-- @example cmin-ayni-islem
SELECT xmin, count(*) AS satir,
       count(*) FILTER (WHERE cmin = cmax) AS cmin_cmax_esit
FROM hareket
GROUP BY xmin;

-- @example cmin-select-saymaz
SELECT 1;
INSERT INTO hareket VALUES ('HK-1002', 'kabul edildi');
SELECT 2;
SELECT 3;
INSERT INTO hareket VALUES ('HK-1002', 'yolda');
SELECT olay, cmin FROM hareket WHERE takip_no = 'HK-1002';

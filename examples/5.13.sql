-- 5.13 Table Partitioning
-- Cüzdan: every payment goes into one huge islem (transaction) table.
-- Recent months are queried all day; old months are archived and dropped.

-- ===== A partitioned table =====

-- @example kurulum
CREATE TABLE islem (
    islem_id  bigint NOT NULL,
    hesap_no  integer NOT NULL,
    tarih     date NOT NULL,
    tutar     numeric NOT NULL
) PARTITION BY RANGE (tarih);
CREATE TABLE islem_2026_09 PARTITION OF islem FOR VALUES FROM ('2026-09-01') TO ('2026-10-01');
CREATE TABLE islem_2026_10 PARTITION OF islem FOR VALUES FROM ('2026-10-01') TO ('2026-11-01');
CREATE TABLE islem_2026_11 PARTITION OF islem FOR VALUES FROM ('2026-11-01') TO ('2026-12-01');
CREATE TABLE islem_2026_12 PARTITION OF islem FOR VALUES FROM ('2026-12-01') TO ('2027-01-01');
INSERT INTO islem
SELECT g, g % 40 + 1, DATE '2026-09-01' + (g % 122), (g * 37) % 500 + 10
FROM generate_series(1, 1200) AS g;

-- @example dagilim
SELECT tableoid::regclass AS bolum, count(*), min(tarih), max(tarih)
FROM islem GROUP BY bolum ORDER BY bolum;

-- @example depolama
SELECT relname, relkind, pg_relation_size(oid) AS bayt
FROM pg_class WHERE relname LIKE 'islem%' AND relkind IN ('p', 'r')
ORDER BY relname;

-- @example sinir
INSERT INTO islem VALUES (5001, 1, '2026-10-01', 100)
RETURNING tableoid::regclass AS bolum, tarih;

-- @example bolum-yok error
INSERT INTO islem VALUES (5002, 1, '2027-01-05', 100);

-- @example cakisma error
CREATE TABLE islem_hata PARTITION OF islem FOR VALUES FROM ('2026-12-15') TO ('2027-01-15');

-- @example split-yok error
ALTER TABLE islem SPLIT PARTITION islem_2026_12 INTO
    (PARTITION islem_a FOR VALUES FROM ('2026-12-01') TO ('2026-12-16'),
     PARTITION islem_b FOR VALUES FROM ('2026-12-16') TO ('2027-01-01'));

-- @example anahtar-guncelle
UPDATE islem SET tarih = '2026-11-20' WHERE islem_id = 5001
RETURNING tableoid::regclass AS bolum, tarih;

-- ===== Partition pruning =====

-- @example pruning
EXPLAIN (COSTS OFF)
SELECT count(*) FROM islem WHERE tarih BETWEEN '2026-11-01' AND '2026-11-30';

-- @example pruning-kapali
SET enable_partition_pruning = off;
EXPLAIN (COSTS OFF)
SELECT count(*) FROM islem WHERE tarih BETWEEN '2026-11-01' AND '2026-11-30';
RESET enable_partition_pruning;

-- @example pruning-anahtar-yok
EXPLAIN (COSTS OFF)
SELECT count(*) FROM islem WHERE hesap_no = 7;

-- @example pruning-fonksiyon
EXPLAIN (COSTS OFF)
SELECT count(*) FROM islem WHERE date_trunc('month', tarih) = '2026-11-01';

-- @example pruning-calisma
SET plan_cache_mode = force_generic_plan;
PREPARE gunluk(date) AS SELECT count(*) FROM islem WHERE tarih = $1;
EXPLAIN (COSTS OFF) EXECUTE gunluk('2026-11-10');
DEALLOCATE gunluk;
RESET plan_cache_mode;

-- ===== Keys and indexes =====

-- @example pk-hata error
ALTER TABLE islem ADD PRIMARY KEY (islem_id);

-- @example pk-tamam
ALTER TABLE islem ADD PRIMARY KEY (islem_id, tarih);
SELECT tablename, indexname FROM pg_indexes
WHERE tablename LIKE 'islem%' ORDER BY tablename;

-- @example index-yayilir
CREATE INDEX ON islem (hesap_no);
SELECT tablename, indexname FROM pg_indexes
WHERE tablename LIKE 'islem%' AND indexdef LIKE '%(hesap_no)%' ORDER BY tablename;

-- @example kolon-eklenemez error
ALTER TABLE islem_2026_11 ADD COLUMN aciklama text;

-- ===== The default partition =====

-- @example default
CREATE TABLE islem_diger PARTITION OF islem DEFAULT;
INSERT INTO islem VALUES (5002, 1, '2027-01-05', 100)
RETURNING tableoid::regclass AS bolum, tarih;

-- @example pruning-default
EXPLAIN (COSTS OFF)
SELECT count(*) FROM islem WHERE tarih >= '2026-12-01';

-- ===== Maintenance =====

-- @example attach-default-hata error
CREATE TABLE islem_2027_01 (LIKE islem INCLUDING DEFAULTS INCLUDING CONSTRAINTS);
ALTER TABLE islem ATTACH PARTITION islem_2027_01
    FOR VALUES FROM ('2027-01-01') TO ('2027-02-01');

-- @example attach
CREATE TABLE islem_2027_01 (LIKE islem INCLUDING DEFAULTS INCLUDING CONSTRAINTS);
ALTER TABLE islem_2027_01 ADD CONSTRAINT ocak_2027
    CHECK (tarih >= DATE '2027-01-01' AND tarih < DATE '2027-02-01');
WITH tasinan AS (
    DELETE FROM islem_diger
    WHERE tarih >= '2027-01-01' AND tarih < '2027-02-01'
    RETURNING *
)
INSERT INTO islem_2027_01 SELECT * FROM tasinan;
INSERT INTO islem_2027_01 VALUES (5003, 2, '2027-01-02', 250);
ALTER TABLE islem ATTACH PARTITION islem_2027_01
    FOR VALUES FROM ('2027-01-01') TO ('2027-02-01');
ALTER TABLE islem_2027_01 DROP CONSTRAINT ocak_2027;
SELECT tableoid::regclass AS bolum, count(*) FROM islem GROUP BY bolum ORDER BY bolum;

-- @example eski-sil
DROP TABLE islem_2026_09;
SELECT count(*) AS kalan FROM islem;

-- @example detach-concurrently-hata error
ALTER TABLE islem DETACH PARTITION islem_2026_10 CONCURRENTLY;

-- @example detach
ALTER TABLE islem DETACH PARTITION islem_2026_10;
SELECT count(*) AS islem_tablosunda FROM islem;
SELECT count(*) AS arsivde, (SELECT relispartition FROM pg_class
                             WHERE relname = 'islem_2026_10') AS hala_bolum_mu
FROM islem_2026_10;

-- @example truncate-only error
TRUNCATE ONLY islem;

-- @example alt-bolum-pk-hata error
CREATE TABLE islem_2027_02 PARTITION OF islem
    FOR VALUES FROM ('2027-02-01') TO ('2027-03-01')
    PARTITION BY HASH (hesap_no);

-- @example alt-bolum
CREATE TABLE islem_2027_02 PARTITION OF islem
    FOR VALUES FROM ('2027-02-01') TO ('2027-03-01')
    PARTITION BY HASH (islem_id);
CREATE TABLE islem_2027_02_h0 PARTITION OF islem_2027_02 FOR VALUES WITH (MODULUS 2, REMAINDER 0);
CREATE TABLE islem_2027_02_h1 PARTITION OF islem_2027_02 FOR VALUES WITH (MODULUS 2, REMAINDER 1);
SELECT relid, parentrelid, isleaf, level FROM pg_partition_tree('islem');

-- ===== List and hash =====

-- @example list
CREATE TABLE hesap (
    hesap_no     integer NOT NULL,
    para_birimi  text NOT NULL,
    bakiye       numeric
) PARTITION BY LIST (para_birimi);
CREATE TABLE hesap_try   PARTITION OF hesap FOR VALUES IN ('TRY');
CREATE TABLE hesap_doviz PARTITION OF hesap FOR VALUES IN ('USD', 'EUR');
INSERT INTO hesap VALUES (1, 'TRY', 500), (2, 'USD', 40), (3, 'EUR', 25), (4, 'TRY', 1200);
SELECT tableoid::regclass AS bolum, hesap_no, para_birimi FROM hesap ORDER BY hesap_no;

-- @example list-yok error
INSERT INTO hesap VALUES (5, 'GBP', 10);

-- @example hash
CREATE TABLE kullanici (kullanici_id integer NOT NULL, ad text) PARTITION BY HASH (kullanici_id);
CREATE TABLE kullanici_0 PARTITION OF kullanici FOR VALUES WITH (MODULUS 4, REMAINDER 0);
CREATE TABLE kullanici_1 PARTITION OF kullanici FOR VALUES WITH (MODULUS 4, REMAINDER 1);
CREATE TABLE kullanici_2 PARTITION OF kullanici FOR VALUES WITH (MODULUS 4, REMAINDER 2);
CREATE TABLE kullanici_3 PARTITION OF kullanici FOR VALUES WITH (MODULUS 4, REMAINDER 3);
INSERT INTO kullanici SELECT g, 'kullanıcı ' || g FROM generate_series(1, 1000) AS g;
SELECT tableoid::regclass AS bolum, count(*) FROM kullanici GROUP BY bolum ORDER BY bolum;

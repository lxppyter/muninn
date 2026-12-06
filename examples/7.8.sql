-- 7.8 WITH Queries (Common Table Expressions)
-- Hızlı Kargo: a report built in named steps, the depot hierarchy and the
-- route network walked recursively, and delivered shipments archived in a
-- single statement.

-- @example kurulum
CREATE TABLE merkez (
    merkez_id  integer PRIMARY KEY,
    ad         text NOT NULL,
    ust_id     integer REFERENCES merkez
);
INSERT INTO merkez VALUES
    (1, 'Genel Müdürlük',   NULL),
    (2, 'Marmara Bölge',    1),
    (3, 'Ege Bölge',        1),
    (4, 'İstanbul Aktarma', 2),
    (5, 'Bursa Şube',       2),
    (6, 'Kadıköy Şube',     4),
    (7, 'Beşiktaş Şube',    4),
    (8, 'İzmir Aktarma',    3),
    (9, 'Bornova Şube',     8);
CREATE TABLE hat (
    kaynak     text NOT NULL,
    hedef      text NOT NULL,
    sure_saat  integer NOT NULL,
    PRIMARY KEY (kaynak, hedef)
);
INSERT INTO hat VALUES
    ('İstanbul', 'Ankara', 6),
    ('İstanbul', 'Bursa',  2),
    ('Ankara',   'İzmir',  8),
    ('Ankara',   'Adana',  7),
    ('Bursa',    'İzmir',  5),
    ('İzmir',    'İstanbul', 7);
CREATE TABLE gonderi (
    gonderi_no  integer PRIMARY KEY,
    sehir       text NOT NULL,
    durum       text NOT NULL,
    agirlik_kg  numeric(5,1) NOT NULL
);
INSERT INTO gonderi VALUES
    (1, 'İstanbul', 'teslim', 2.0),
    (2, 'İstanbul', 'yolda',  4.5),
    (3, 'Ankara',   'teslim', 1.5),
    (4, 'İzmir',    'yolda',  9.0),
    (5, 'İstanbul', 'teslim', 6.0),
    (6, 'Bursa',    'yolda',  0.5);
CREATE TABLE gonderi_arsiv (LIKE gonderi);

-- ===== SELECT in WITH =====

-- @example adimlar
WITH sehir_toplam AS (
    SELECT sehir, sum(agirlik_kg) AS toplam_kg
    FROM gonderi
    GROUP BY sehir
), yogun_sehir AS (
    SELECT sehir
    FROM sehir_toplam
    WHERE toplam_kg > (SELECT avg(toplam_kg) FROM sehir_toplam)
)
SELECT sehir, durum, count(*) AS adet, sum(agirlik_kg) AS kg
FROM gonderi
WHERE sehir IN (SELECT sehir FROM yogun_sehir)
GROUP BY sehir, durum
ORDER BY sehir, durum;

-- ===== Recursive queries =====

-- @example sayac
WITH RECURSIVE t(n) AS (
    VALUES (1)
  UNION ALL
    SELECT n + 1 FROM t WHERE n < 5
)
SELECT n FROM t;

-- @example recursive-unutma error
WITH t(n) AS (
    VALUES (1)
  UNION ALL
    SELECT n + 1 FROM t WHERE n < 5
)
SELECT n FROM t;

-- @example agac
WITH RECURSIVE alt AS (
    SELECT merkez_id, ad, 1 AS seviye
    FROM merkez WHERE ad = 'Marmara Bölge'
  UNION ALL
    SELECT m.merkez_id, m.ad, a.seviye + 1
    FROM merkez m JOIN alt a ON m.ust_id = a.merkez_id
)
SELECT * FROM alt ORDER BY seviye, merkez_id;

-- @example yol
WITH RECURSIVE alt AS (
    SELECT merkez_id, ad, ARRAY[ad] AS yol
    FROM merkez WHERE ust_id IS NULL
  UNION ALL
    SELECT m.merkez_id, m.ad, a.yol || m.ad
    FROM merkez m JOIN alt a ON m.ust_id = a.merkez_id
)
SELECT array_to_string(yol, ' › ') AS yol FROM alt
WHERE merkez_id IN (6, 9)
ORDER BY merkez_id;

-- @example search-derinlik
WITH RECURSIVE alt AS (
    SELECT merkez_id, ad, ust_id FROM merkez WHERE ust_id IS NULL
  UNION ALL
    SELECT m.merkez_id, m.ad, m.ust_id
    FROM merkez m JOIN alt a ON m.ust_id = a.merkez_id
) SEARCH DEPTH FIRST BY merkez_id SET sira
SELECT merkez_id, ad FROM alt ORDER BY sira;

-- @example search-genislik
WITH RECURSIVE alt AS (
    SELECT merkez_id, ad, ust_id FROM merkez WHERE ust_id IS NULL
  UNION ALL
    SELECT m.merkez_id, m.ad, m.ust_id
    FROM merkez m JOIN alt a ON m.ust_id = a.merkez_id
) SEARCH BREADTH FIRST BY merkez_id SET sira
SELECT merkez_id, ad FROM alt ORDER BY sira;

-- ===== Cycles =====

-- @example dongu-limit
WITH RECURSIVE rota AS (
    SELECT 'İstanbul' AS sehir, 0 AS toplam
  UNION ALL
    SELECT h.hedef, r.toplam + h.sure_saat
    FROM hat h JOIN rota r ON h.kaynak = r.sehir
)
SELECT * FROM rota LIMIT 10;

-- @example dongu-elle
WITH RECURSIVE rota AS (
    SELECT hedef AS sehir, sure_saat AS toplam, ARRAY['İstanbul', hedef] AS yol
    FROM hat WHERE kaynak = 'İstanbul'
  UNION ALL
    SELECT h.hedef, r.toplam + h.sure_saat, r.yol || h.hedef
    FROM hat h JOIN rota r ON h.kaynak = r.sehir
    WHERE NOT h.hedef = ANY(r.yol)
)
SELECT array_to_string(yol, ' → ') AS yol, toplam FROM rota
ORDER BY toplam, yol;

-- @example cycle
WITH RECURSIVE rota AS (
    SELECT 'İstanbul' AS sehir, 0 AS toplam
  UNION ALL
    SELECT h.hedef, r.toplam + h.sure_saat
    FROM hat h JOIN rota r ON h.kaynak = r.sehir
) CYCLE sehir SET dongu USING yol
SELECT sehir, toplam, dongu, yol FROM rota
ORDER BY toplam, sehir;

-- ===== Materialization =====

-- @example inline
EXPLAIN (COSTS off)
WITH g AS (SELECT * FROM gonderi)
SELECT * FROM g WHERE gonderi_no = 4;

-- @example materialized
EXPLAIN (COSTS off)
WITH g AS MATERIALIZED (SELECT * FROM gonderi)
SELECT * FROM g WHERE gonderi_no = 4;

-- ===== Data-modifying statements in WITH =====

-- @example ayni-anlik
WITH artir AS (
    UPDATE gonderi SET agirlik_kg = agirlik_kg + 1 WHERE gonderi_no = 6
    RETURNING gonderi_no, agirlik_kg
)
SELECT g.gonderi_no, g.agirlik_kg AS tablodaki, a.agirlik_kg AS returning_ile
FROM gonderi g JOIN artir a USING (gonderi_no);

-- @example arsivle
WITH tasinan AS (
    DELETE FROM gonderi WHERE durum = 'teslim'
    RETURNING *
)
INSERT INTO gonderi_arsiv
SELECT * FROM tasinan
RETURNING gonderi_no, sehir;

-- @example arsiv-sonrasi
SELECT 'gonderi' AS tablo, count(*) FROM gonderi
UNION ALL
SELECT 'gonderi_arsiv', count(*) FROM gonderi_arsiv;

-- @example kullanilmayan
WITH sil AS (
    DELETE FROM gonderi_arsiv RETURNING *
)
SELECT 'sil hiç okunmadı' AS not;
SELECT count(*) AS arsivde_kalan FROM gonderi_arsiv;

-- 9.22 Aggregate Functions
-- Patili Veteriner: monthly summary per vet, median fee, unpaid visits.

-- @example kurulum
CREATE TABLE veterinerler (ad text PRIMARY KEY);
INSERT INTO veterinerler VALUES ('Dr. Aslı'), ('Dr. Kerem'), ('Dr. Nil');
CREATE TABLE randevular (
  id        int PRIMARY KEY,
  hasta     text NOT NULL,
  veteriner text NOT NULL REFERENCES veterinerler,
  islem     text NOT NULL,
  ucret     numeric(8,2),          -- NULL: henüz fiyatlanmadı
  odendi    boolean NOT NULL
);
INSERT INTO randevular VALUES
  (1, 'Pamuk',   'Dr. Aslı',  'aşı',      450.00, true),
  (2, 'Karabaş', 'Dr. Aslı',  'muayene',  300.00, true),
  (3, 'Pamuk',   'Dr. Aslı',  'muayene',  300.00, false),
  (4, 'Boncuk',  'Dr. Kerem', 'ameliyat', 6500.00, true),
  (5, 'Duman',   'Dr. Kerem', 'muayene',  300.00, true),
  (6, 'Tarçın',  'Dr. Kerem', 'kontrol',  NULL,   false),
  (7, 'Boncuk',  'Dr. Kerem', 'kontrol',  250.00, true);
SELECT * FROM randevular ORDER BY id;

-- @example count
SELECT count(*)              AS randevu,
       count(ucret)          AS fiyatlanan,
       count(DISTINCT hasta) AS farkli_hasta
FROM randevular;

-- @example sum-avg
SELECT veteriner,
       sum(ucret)               AS ciro,
       round(avg(ucret), 2)     AS ortalama,
       min(ucret), max(ucret)
FROM randevular
GROUP BY veteriner
ORDER BY veteriner;

-- @example bos-grup
SELECT v.ad,
       count(*)            AS count_yildiz,
       count(r.id)         AS randevu,
       sum(r.ucret)        AS ciro,
       coalesce(sum(r.ucret), 0) AS ciro_0
FROM veterinerler AS v
LEFT JOIN randevular AS r ON r.veteriner = v.ad
GROUP BY v.ad
ORDER BY v.ad;

-- @example having
SELECT hasta, count(*) AS ziyaret, sum(ucret) AS toplam
FROM randevular
WHERE islem <> 'aşı'
GROUP BY hasta
HAVING count(*) >= 2
ORDER BY hasta;

-- @example liste
SELECT veteriner,
       string_agg(hasta, ', ' ORDER BY hasta) AS hastalar,
       array_agg(DISTINCT islem)              AS islemler,
       bool_and(odendi)                       AS hepsi_odendi,
       bool_or(NOT odendi)                    AS odenmemis_var
FROM randevular
GROUP BY veteriner
ORDER BY veteriner;

-- @example medyan
SELECT round(avg(ucret), 2)                                  AS ortalama,
       percentile_cont(0.5) WITHIN GROUP (ORDER BY ucret)    AS medyan,
       percentile_cont(0.9) WITHIN GROUP (ORDER BY ucret)    AS yuzde_90,
       mode() WITHIN GROUP (ORDER BY ucret)                  AS en_sik
FROM randevular;

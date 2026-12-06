-- 4.2 Value Expressions
-- One small dataset is used through the whole page: a bookshop chain
-- called "Sayfa" with branches (sube), sales (satis) and customers (musteri).

-- @example kurulum
CREATE TABLE sube (ad text PRIMARY KEY, sehir text);
INSERT INTO sube VALUES
  ('Kadıköy', 'İstanbul'), ('Beşiktaş', 'İstanbul'),
  ('Çankaya', 'Ankara'),   ('Bornova', 'İzmir');

CREATE TABLE satis (
  id      int PRIMARY KEY,
  sube    text REFERENCES sube,
  kasiyer text,
  tutar   numeric(8,2),
  tarih   date,
  kitaplar text[]
);
INSERT INTO satis VALUES
  (1, 'Kadıköy',  'Ece',   120.00, '2026-12-01', ARRAY['Sefiller']),
  (2, 'Kadıköy',  'Ece',    80.00, '2026-12-01', ARRAY['Kürk Mantolu Madonna']),
  (3, 'Kadıköy',  'Mert',  200.00, '2026-12-02', ARRAY['Suç ve Ceza', 'Martin Eden']),
  (4, 'Beşiktaş', 'Selin',  80.00, '2026-12-01', ARRAY['Simyacı']),
  (5, 'Beşiktaş', 'Selin',   NULL, '2026-12-02', ARRAY['Dune']),
  (6, 'Beşiktaş', 'Can',   150.00, '2026-12-03', ARRAY['Dune', 'Vakıf']),
  (7, 'Çankaya',  'Deniz',  80.00, '2026-12-02', ARRAY['Sefiller']),
  (8, 'Çankaya',  'Deniz', 300.00, '2026-12-03', ARRAY['Yüzüklerin Efendisi', 'Hobbit', 'Silmarillion']);

CREATE TYPE adres AS (sehir text, ilce text, posta_kodu text);
CREATE TABLE musteri (id int PRIMARY KEY, ad text, adres adres, telefonlar text[]);
INSERT INTO musteri VALUES
  (1, 'Ayşe',  ROW('İstanbul', 'Kadıköy', '34710'), ARRAY['0532 000 00 01']),
  (2, 'Burak', ROW('Ankara', 'Çankaya', '06690'),   ARRAY['0533 000 00 02', '0312 000 00 02']),
  (3, 'Zeynep', ROW('İzmir', 'Bornova', '35040'),   NULL);

SELECT * FROM satis ORDER BY id;

-- @example ifade-yerleri
SELECT kasiyer, tutar * 1.20 AS kdvli
FROM satis
WHERE tutar > 100
ORDER BY id;

-- ======================= 4.2.1 Column references =======================

-- @example kolon-belirsiz error
SELECT ad, id FROM sube, musteri;

-- @example kolon-nitelikli
SELECT s.ad AS sube, m.ad AS musteri
FROM sube AS s, musteri AS m
WHERE s.ad = (m.adres).ilce;

-- ======================= 4.2.2 Positional parameters ===================

-- @example parametre-prepare
PREPARE sube_satislari(text) AS
  SELECT id, kasiyer, tutar FROM satis WHERE sube = $1 ORDER BY id;
EXECUTE sube_satislari('Kadıköy');

-- @example parametre-prepare-2
EXECUTE sube_satislari('Çankaya');

-- @example parametre-fonksiyon
CREATE FUNCTION sube_cirosu(text) RETURNS numeric AS $$
  SELECT sum(tutar) FROM satis WHERE sube = $1
$$ LANGUAGE sql;
SELECT ad, sube_cirosu(ad) AS ciro FROM sube ORDER BY ad;

-- ======================= 4.2.3 Subscripts ==============================

-- @example indis-temel
SELECT id, kitaplar, kitaplar[1] AS ilk, kitaplar[2] AS ikinci, kitaplar[2:3] AS dilim
FROM satis
WHERE id IN (3, 8);

-- @example indis-ozel
SELECT (ARRAY[10, 20, 30])[1.6] AS yuvarlanir,
       (ARRAY[10, 20, 30])[5]   AS disarida,
       (ARRAY[10, 20, 30])[2:9] AS tasan_dilim,
       (ARRAY[10, 20, 30])[:2]  AS bastan,
       (ARRAY[10, 20, 30])[2:]  AS sona_kadar;

-- @example indis-parantezsiz error
SELECT string_to_array('Dune,Vakıf,Hobbit', ',')[2];

-- @example indis-parantezli
SELECT (string_to_array('Dune,Vakıf,Hobbit', ','))[2] AS ikinci_kitap;

-- @example indis-iki-boyut
SELECT (ARRAY[[1, 2, 3], [4, 5, 6]])[2][3] AS satir2_sutun3,
       (ARRAY[[1, 2, 3], [4, 5, 6]])[1:2][2:3] AS alt_matris;

-- ======================= 4.2.4 Field selection =========================

-- @example alan-secimi
SELECT ad, adres, (adres).sehir, (adres).posta_kodu
FROM musteri
ORDER BY id;

-- @example alan-parantezsiz error
SELECT ad, adres.sehir FROM musteri;

-- @example alan-tablo-adiyla
SELECT m.ad, (m.adres).ilce FROM musteri AS m ORDER BY m.id;

-- @example alan-yildiz
SELECT ad, (adres).* FROM musteri ORDER BY id;

-- @example alan-fonksiyon-gibi
SELECT ad(musteri), musteri.ad FROM musteri ORDER BY id;

-- ======================= 4.2.5 / 4.2.6 Operators and functions ==========

-- @example operator-cagri
SELECT 2 + 3          AS ikili,
       - 5            AS tekli,
       NOT true       AS not_tekli,
       2 OPERATOR(pg_catalog.*) 3 AS nitelikli;

-- @example fonksiyon-cagri
SELECT sqrt(2)                   AS kok_iki,
       round(sqrt(2)::numeric, 3) AS yuvarlak,
       upper('kitap')            AS buyuk,
       pg_catalog.length('Dune') AS uzunluk,
       now() IS NOT NULL         AS argumansiz;

-- ======================= 4.2.7 Aggregates ==============================

-- @example toplama-dokuman
WITH vals (f1) AS (VALUES (1), (3), (4), (3), (2), (NULL))
SELECT count(*) AS total, count(f1) AS non_null, count(DISTINCT f1) AS "distinct"
FROM vals;

-- @example toplama-satis
SELECT count(*)                AS satir,
       count(tutar)            AS tutari_olan,
       count(DISTINCT kasiyer) AS kasiyer_sayisi,
       sum(tutar)              AS toplam,
       avg(tutar)              AS ortalama,
       min(tutar)              AS en_az,
       max(tutar)              AS en_cok
FROM satis;

-- @example toplama-grup
SELECT sube, count(*) AS satis_sayisi, sum(tutar) AS ciro
FROM satis
GROUP BY sube
ORDER BY sube;

-- @example toplama-sira-yok
SELECT sube, string_agg(kasiyer, ', ') AS kasiyerler
FROM satis
GROUP BY sube
ORDER BY sube;

-- @example toplama-sira
SELECT sube,
       string_agg(kasiyer, ', ' ORDER BY kasiyer DESC) AS kasiyerler,
       array_agg(tutar ORDER BY tutar) AS tutarlar
FROM satis
GROUP BY sube
ORDER BY sube;

-- @example toplama-sira-yanlis error
SELECT sube, string_agg(kasiyer ORDER BY kasiyer, ', ') AS kasiyerler
FROM satis
GROUP BY sube
ORDER BY sube;

-- @example toplama-distinct
SELECT sube,
       array_agg(kasiyer ORDER BY kasiyer)          AS hepsi,
       array_agg(DISTINCT kasiyer ORDER BY kasiyer) AS tekil
FROM satis
GROUP BY sube
ORDER BY sube;

-- @example toplama-distinct-sira-hata error
SELECT array_agg(DISTINCT kasiyer ORDER BY tutar) FROM satis;

-- @example toplama-filter
SELECT sube,
       count(*)                            AS tum_satislar,
       count(*) FILTER (WHERE tutar >= 100) AS buyuk_satislar,
       sum(tutar) FILTER (WHERE tarih = '2026-12-01') AS ilk_gun_cirosu
FROM satis
GROUP BY sube
ORDER BY sube;

-- @example toplama-yuzdelik
SELECT percentile_cont(0.5) WITHIN GROUP (ORDER BY tutar) AS medyan_ara_deger,
       percentile_disc(0.5) WITHIN GROUP (ORDER BY tutar) AS medyan_gercek_deger,
       avg(tutar) AS ortalama
FROM satis;

-- @example toplama-where-hata error
SELECT sube FROM satis WHERE sum(tutar) > 300 GROUP BY sube;

-- @example toplama-having
SELECT sube, sum(tutar) AS ciro
FROM satis
GROUP BY sube
HAVING sum(tutar) > 300
ORDER BY sube;

-- ======================= 4.2.8 Window functions ========================

-- @example pencere-vs-grup
SELECT id, sube, tutar,
       sum(tutar) OVER (PARTITION BY sube) AS sube_cirosu,
       round(100 * tutar / sum(tutar) OVER (PARTITION BY sube), 1) AS yuzde
FROM satis
ORDER BY sube, id;

-- @example pencere-kumulatif
SELECT sube, id, tutar,
       sum(tutar) OVER (PARTITION BY sube ORDER BY id) AS kumulatif
FROM satis
ORDER BY sube, id;

-- @example pencere-sira
SELECT id, kasiyer, tutar,
       row_number() OVER w AS row_number,
       rank()       OVER w AS rank,
       dense_rank() OVER w AS dense_rank
FROM satis
WHERE tutar IS NOT NULL
WINDOW w AS (ORDER BY tutar DESC)
ORDER BY tutar DESC, id;

-- @example pencere-akran-tuzagi
SELECT tarih, id, tutar,
       sum(tutar) OVER (ORDER BY tarih)                  AS varsayilan_cerceve,
       sum(tutar) OVER (ORDER BY tarih, id ROWS UNBOUNDED PRECEDING) AS satir_satir
FROM satis
ORDER BY tarih, id;

-- @example pencere-last-value
SELECT id, tutar,
       last_value(id) OVER (ORDER BY id) AS varsayilan_cerceve,
       last_value(id) OVER (ORDER BY id
                            ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING) AS tum_bolum
FROM satis
ORDER BY id;

-- @example pencere-where-hata error
SELECT id FROM satis WHERE rank() OVER (ORDER BY tutar DESC) = 1;

-- @example pencere-filter
SELECT id, sube, tutar,
       count(*) FILTER (WHERE tutar >= 100) OVER (PARTITION BY sube) AS subedeki_buyuk_satis
FROM satis
ORDER BY sube, id;

-- ======================= 4.2.9 Type casts ==============================

-- @example cast-iki-yazim
SELECT CAST('42' AS integer) AS standart,
       '42'::integer         AS postgresql,
       pg_typeof('42'::integer) AS tip;

-- @example cast-calisma-zamani
SELECT tutar, tutar::integer AS tam, tutar::text || ' TL' AS metin
FROM satis
WHERE id IN (1, 3);

-- @example cast-gecersiz error
SELECT 'kırk iki'::integer;

-- @example cast-otomatik
CREATE TABLE stok (kitap text, adet integer);
INSERT INTO stok VALUES ('Dune', '7');
SELECT kitap, adet, pg_typeof(adet) FROM stok;

-- @example cast-otomatik-yok error
SELECT length(7);

-- @example cast-otomatik-acik
SELECT length(7::text) AS uzunluk, 'Dune ' || 7 AS birlesik;

-- @example cast-fonksiyon-gibi
SELECT float8('3.5') AS f, int4('42') AS i, "timestamp"('2026-12-05') AS ts;

-- @example cast-fonksiyon-gibi-hata error
SELECT double precision('3.5');

-- @example cast-timestamp-hata error
SELECT timestamp('2026-12-05');

-- ======================= 4.2.10 Collation ==============================

-- @example collate-siralama
SELECT array_agg(kelime ORDER BY kelime COLLATE "C")           AS c_sirasi,
       array_agg(kelime ORDER BY kelime COLLATE "tr-TR-x-icu") AS turkce_sira
FROM unnest(ARRAY['zeytin', 'çay', 'cam', 'şeker', 'sabun', 'ırmak',
                  'incir', 'İzmir', 'oya', 'ödev', 'uçak', 'ütü']) AS kelime;

-- @example collate-buyuk-harf
SELECT upper('istanbul')                         AS varsayilan,
       upper('istanbul' COLLATE "tr-TR-x-icu")   AS turkce,
       lower('ISPARTA')                          AS varsayilan_kucuk,
       lower('ISPARTA' COLLATE "tr-TR-x-icu")    AS turkce_kucuk;

-- @example collate-karsilastirma
SELECT 'çay' < 'zeytin' COLLATE "C"           AS c_ile,
       'çay' < 'zeytin' COLLATE "tr-TR-x-icu" AS turkce_ile;

-- @example collate-hata error
SELECT ('çay' < 'zeytin') COLLATE "C";

-- ======================= 4.2.11 Scalar subqueries ======================

-- @example altsorgu-skaler
SELECT ad,
       (SELECT max(tutar) FROM satis WHERE satis.sube = sube.ad) AS en_buyuk_satis
FROM sube
ORDER BY ad;

-- @example altsorgu-cok-satir error
SELECT ad, (SELECT tutar FROM satis WHERE satis.sube = sube.ad) FROM sube;

-- @example altsorgu-cok-kolon error
SELECT (SELECT id, tutar FROM satis WHERE id = 1);

-- @example altsorgu-bos
SELECT (SELECT tutar FROM satis WHERE id = 999) AS bulunamadi,
       (SELECT tutar FROM satis WHERE id = 999) IS NULL AS null_mu;

-- ======================= 4.2.12 Array constructors =====================

-- @example dizi-kurucu
SELECT ARRAY[1, 2, 3 + 4] AS dizi,
       ARRAY[1, 2, 22.7]::integer[] AS tamsayi_dizi,
       ARRAY['Dune', 'Vakıf'] AS metin_dizi;

-- @example dizi-cok-boyut
SELECT ARRAY[ARRAY[1, 2], ARRAY[3, 4]] AS uzun_yazim,
       ARRAY[[1, 2], [3, 4]]           AS kisa_yazim;

-- @example dizi-dikdortgen-hata error
SELECT ARRAY[[1, 2], [3]];

-- @example dizi-bos-hata error
SELECT ARRAY[];

-- @example dizi-bos
SELECT ARRAY[]::integer[] AS bos, cardinality(ARRAY[]::integer[]) AS eleman_sayisi;

-- @example dizi-altsorgu
SELECT ARRAY(SELECT ad FROM sube ORDER BY ad) AS subeler,
       ARRAY(SELECT ARRAY[i, i * i] FROM generate_series(1, 4) AS i) AS kareler;

-- ======================= 4.2.13 Row constructors =======================

-- @example satir-kurucu
SELECT ROW(1, 2.5, 'bu bir test') AS row_ile,
       (1, 2.5, 'bu bir test')    AS row_siz,
       pg_typeof(ROW(1, 2.5, 'bu bir test')) AS tip;

-- @example satir-karsilastirma
SELECT (2026, 12, 5) > (2026, 11, 30) AS tarih_gibi,
       ('Kadıköy', 1) = ('Kadıköy', 1) AS esit;

-- @example satir-yildiz
SELECT ROW(s.*, 'yeni alan') AS genisletilmis, ROW(s, 'yeni alan') AS ic_ice
FROM sube AS s
WHERE ad = 'Bornova';

-- @example satir-adres-ekle
INSERT INTO musteri VALUES (4, 'Deniz', ROW('Ankara', 'Yenimahalle', '06170'), ARRAY[]::text[]);
SELECT id, ad, adres FROM musteri WHERE id = 4;

-- @example satir-tip-kur
CREATE FUNCTION sehir_ver(adres) RETURNS text AS 'SELECT $1.sehir' LANGUAGE sql;
CREATE TYPE kargo AS (sehir text, agirlik_kg numeric);
CREATE FUNCTION sehir_ver(kargo) RETURNS text AS 'SELECT $1.sehir' LANGUAGE sql;

-- @example satir-tip-belirsiz error
SELECT sehir_ver(ROW('İzmir', 'Bornova', '35040'));

-- @example satir-tip-cast
SELECT sehir_ver(ROW('İzmir', 'Bornova', '35040')::adres) AS adresten,
       sehir_ver(CAST(ROW('Bursa', 2.5) AS kargo))        AS kargodan;

-- ======================= 4.2.14 Evaluation rules =======================

-- @example degerlendirme-sabit error
SELECT CASE WHEN id > 0 THEN id ELSE 1/0 END FROM satis;

-- @example degerlendirme-toplama-kur
CREATE TABLE bolum (ad text, calisan int, gider numeric);
INSERT INTO bolum VALUES ('Satış', 4, 1000), ('Depo', 2, 300), ('Yeni', 0, 50);

-- @example degerlendirme-toplama error
SELECT CASE WHEN min(calisan) > 0 THEN avg(gider / calisan) END AS kisi_basi
FROM bolum;

-- @example degerlendirme-toplama-cozum
SELECT avg(gider / calisan) FILTER (WHERE calisan > 0) AS filter_ile,
       avg(gider / NULLIF(calisan, 0))                AS nullif_ile
FROM bolum;

-- @example degerlendirme-guvenli
SELECT ad FROM bolum WHERE calisan > 0 AND gider > 200 * calisan;

-- @example degerlendirme-explain error
EXPLAIN SELECT CASE WHEN id > 0 THEN id ELSE 1/0 END FROM satis;

-- @example degerlendirme-explain-guvenli
EXPLAIN (COSTS OFF) SELECT CASE WHEN id > 0 THEN id ELSE 1/id END FROM satis;

-- @example ifade-haritasi
PREPARE harita(numeric) AS
SELECT sube,
       upper(kasiyer),
       (tutar * 1.20),
       kitaplar[1],
       tarih::text,
       sum(tutar) OVER (PARTITION BY sube),
       (SELECT max(tutar) FROM satis),
       ARRAY[sube, kasiyer],
       ROW(id, 'Sayfa'),
       (ROW(id, kasiyer)).f2,
       kasiyer COLLATE "tr-TR-x-icu",
       NOT (tutar > $1)
FROM satis;
EXECUTE harita(100);

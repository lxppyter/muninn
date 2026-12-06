-- Examples for section 4.1 Lexical Structure.
-- Run with: npm run examples

-- @example uc-komut
CREATE TABLE my_table (a int, b text);
INSERT INTO my_table VALUES (3, 'hi there');
UPDATE my_table SET a = 5;
SELECT * FROM my_table;

-- @example buyuk-kucuk-harf
uPDaTE my_TabLE SeT a = 7;
SELECT A, b FROM MY_TABLE;

-- @example katalog-musteri
CREATE TABLE MUSTERI (id int);
CREATE TABLE "Musteri" (id int);
SELECT relname AS kaydedilen_ad
FROM pg_class
WHERE relname IN ('musteri', 'Musteri', 'MUSTERI')
ORDER BY relname;

-- @example tirnakli-ad-sorgu
SELECT * FROM Musteri;

-- @example pgadmin-tuzagi-kur
CREATE TABLE "Urunler" (id int);

-- @example pgadmin-tuzagi error
SELECT * FROM Urunler;

-- @example pgadmin-tuzagi-cozum
SELECT * FROM "Urunler";

-- @example turkce-harf
CREATE TABLE ŞEHİR (ad text);
SELECT relname AS kaydedilen_ad
FROM pg_class
WHERE relname LIKE '%eh%';

-- @example turkce-harf-hata error
SELECT * FROM şehir;

-- @example turkce-harf-calisan
SELECT * FROM ŞEHİR;

-- @example ayrilmis-kelime-hata error
CREATE TABLE siparis (id int, order int);

-- @example ayrilmis-kelime-tirnak
CREATE TABLE siparis (id int, "order" int, "sipariş tarihi" date);
SELECT "order", "sipariş tarihi" FROM siparis;

-- @example uzun-ad
SELECT length('müşteri_sipariş_geçmişi_çok_uzun_bir_tablo_adı_ğüşiöç_ğüşiöç') AS karakter,
       octet_length('müşteri_sipariş_geçmişi_çok_uzun_bir_tablo_adı_ğüşiöç_ğüşiöç') AS bayt;

-- @example uzun-ad-kes
CREATE TABLE müşteri_sipariş_geçmişi_çok_uzun_bir_tablo_adı_ğüşiöç_ğüşiöç (id int);
SELECT relname AS kaydedilen_ad, octet_length(relname::text) AS bayt
FROM pg_class
WHERE relname LIKE 'müşteri_sipariş%';

-- @example unicode-ad
SELECT U&"d\0061t\+000061" FROM (SELECT 1 AS data) AS t;

-- @example tek-tirnak
SELECT 'Ali''nin kitabı' AS metin;

-- @example tek-tirnak-hata error
SELECT 'Ali'nin kitabı' AS metin;

-- @example alt-satir-birlesme
SELECT 'Kaynak'
'tan' AS birlesik;

-- @example ayni-satir-hata error
SELECT 'Kaynak' 'tan';

-- @example e-string
SELECT E'birinci satır\nikinci satır' AS e_metin,
       'birinci satır\nikinci satır' AS normal_metin;

-- @example unicode-string
SELECT U&'\0441\043B\043E\043D' AS fil,
       U&'d!0061t!+000061' UESCAPE '!' AS veri;

-- @example dolar
SELECT $$Ali'nin "kitabı" \n$$ AS dolar_tirnak,
       $etiket$İçeride $$ var$etiket$ AS etiketli;

-- @example bit-string
SELECT B'1001' AS ikilik, X'1FF' AS onaltilik;

-- @example sayi-bicimleri
SELECT 42 AS a, 3.5 AS b, 4. AS c, .001 AS d, 5e2 AS e, 1.925e-3 AS f;

-- @example sayi-tabanlari
SELECT 0b100101 AS ikilik, 0o755 AS sekizlik, 0x42f AS onaltilik,
       1_500_000 AS okunakli;

-- @example alt-cizgi-hata error
SELECT 1__500;

-- @example sayi-tipi
SELECT pg_typeof(42)                  AS "42",
       pg_typeof(2147483647)          AS "2147483647",
       pg_typeof(2147483648)          AS "2147483648",
       pg_typeof(9223372036854775807) AS "9223372036854775807",
       pg_typeof(9223372036854775808) AS "9223372036854775808",
       pg_typeof(3.5)                 AS "3.5",
       pg_typeof(5e2)                 AS "5e2";

-- @example tam-sayi-bolme
SELECT 7 / 2 AS tam_sayi_bolme, 7.0 / 2 AS ondalikli_bolme, 7 % 2 AS kalan;

-- @example diger-tipler
SELECT DATE '2026-12-05'          AS bicim1,
       '2026-12-05'::date         AS bicim2,
       CAST('2026-12-05' AS date) AS bicim3,
       pg_typeof('2026-12-05'::date) AS tip;

-- @example operatorler
SELECT 3 ^ 2 AS kare, |/ 16 AS karekok, @ -5 AS mutlak, 'a' || 'b' AS birlestir;

-- @example yorumlar
SELECT 1 /* blok /* iç içe */ yorum */ + 1 AS toplam; -- satır sonuna kadar yorum

-- @example oncelik-temel
SELECT 2 + 3 * 4 AS a, (2 + 3) * 4 AS b;

-- @example oncelik-us
SELECT 2 ^ 3 ^ 2 AS soldan, 2 ^ (3 ^ 2) AS sagdan;

-- @example oncelik-eksi
SELECT -2 ^ 2 AS eksi_once, -(2 ^ 2) AS us_once;

-- @example oncelik-mantik
SELECT true OR false AND false AS parantezsiz,
       (true OR false) AND false AS parantezli;

-- @example oncelik-not
SELECT NOT 1 = 2 AS sonuc;

-- @example oncelik-not-hata error
SELECT (NOT 1) = 2;

-- @example operator-sozdizimi
SELECT 3 OPERATOR(pg_catalog.+) 4 AS toplam;

-- ============ Verification of claims made in text and visuals ============

-- @example ad-kurallari
CREATE TABLE _gecici (musteri_2026 int, ürün text, fiyat$ int);
SELECT attname AS kolon
FROM pg_attribute
WHERE attrelid = '_gecici'::regclass AND attnum > 0
ORDER BY attnum;

-- @example ad-rakamla-baslar error
CREATE TABLE 2026_satis (id int);

-- @example tirnak-icinde-tirnak
SELECT 1 AS "Ali ""Usta""";

-- @example dort-yazilis
SELECT 'Ali''nin "kitabı"'   AS standart,
       E'Ali\'nin "kitabı"'  AS e_kacis,
       $$Ali'nin "kitabı"$$  AS dolar,
       $t$Ali'nin "kitabı"$t$ AS etiketli,
       'Ali''nin "kitabı"' = E'Ali\'nin "kitabı"'
         AND E'Ali\'nin "kitabı"' = $$Ali'nin "kitabı"$$
         AND $$Ali'nin "kitabı"$$ = $t$Ali'nin "kitabı"$t$ AS hepsi_ayni;

-- @example virgul-unutma
SELECT sehir
FROM (VALUES ('Ankara'), ('İzmir')) AS t(sehir)
WHERE sehir IN ('Ankara'
'İzmir');

-- @example virgul-unutma-dogru
SELECT sehir
FROM (VALUES ('Ankara'), ('İzmir')) AS t(sehir)
WHERE sehir IN ('Ankara',
'İzmir');

-- @example dolar-fonksiyon
CREATE FUNCTION selam(ad text) RETURNS text AS $$
  SELECT 'Merhaba, ' || ad || '!';
$$ LANGUAGE sql;
SELECT selam('Ayşe') AS sonuc;

-- @example sayi-tipi-2
SELECT pg_typeof(4.)        AS "4.",
       pg_typeof(1_500_000) AS "1_500_000",
       pg_typeof(0x42f)     AS "0x42f",
       pg_typeof(0x7FFFFFFF + 0) AS "0x7FFFFFFF",
       pg_typeof(0x80000000)     AS "0x80000000";

-- @example tam-sayi-cozum
SELECT 7 / 2 AS integer_bolme, 7::numeric / 2 AS numeric_bolme;

-- @example oncelik-between
SELECT 5 BETWEEN 1 AND 10 = true AS sonuc;

-- @example token-ornekleri
SELECT 'Ali''nin', E'satır\n', $$Ali'nin$$, B'1001', X'1FF';

-- @example token-operatorler
SELECT -2 ^ 2, 10 % 3, 'a' || 'b', '2026-12-05'::date;

-- @example dizi-ozel-karakter
SELECT (ARRAY[10, 20, 30, 40])[1]   AS ilk_eleman,
       (ARRAY[10, 20, 30, 40])[2:3] AS dilim;

-- @example noktali-virgul-metin
SELECT 'a;b' AS metin_icinde, 1 AS "kolon;adi";

-- @example cift-tirnak-deger error
CREATE TABLE kisi (ad text);
INSERT INTO kisi VALUES ('Ali');
SELECT * FROM kisi WHERE ad = "Ali";

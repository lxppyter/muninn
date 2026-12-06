-- 9.4 String Functions and Operators
-- Martı Otel: guest records arrive from three booking channels, each with its
-- own habits. The list must be cleaned, joined and reported.

-- @example kurulum
CREATE TABLE misafir (
    misafir_no  integer PRIMARY KEY,
    ad          text NOT NULL,
    soyad       text,
    eposta      text NOT NULL,
    telefon     text
);
INSERT INTO misafir VALUES
    (1, '  ayşe ',  'yılmaz', 'Ayse.Yilmaz@Gmail.com', '05321234567'),
    (2, 'MEHMET',   'IŞIK',   'mehmet@firma.com.tr',   '05559876543'),
    (3, 'Zeynep',   NULL,     'zeynep@gmail.com',      NULL),
    (4, 'can',      'demir',  'CAN.DEMIR@GMAIL.COM',   '05301112233');

-- @example birlestirme
SELECT misafir_no,
       ad || ' ' || soyad            AS boru_ile,
       concat_ws(' ', ad, soyad)     AS concat_ws_ile
FROM misafir
WHERE misafir_no IN (3, 4)
ORDER BY misafir_no;

-- @example temizle
SELECT misafir_no,
       initcap(trim(ad))  AS ad,
       lower(eposta)      AS eposta
FROM misafir
ORDER BY misafir_no;

-- @example turkce
SELECT upper('istanbul')                       AS upper_varsayilan,
       upper('istanbul' COLLATE "tr-TR-x-icu") AS upper_turkce,
       lower('IŞIK')                           AS lower_varsayilan,
       lower('IŞIK' COLLATE "tr-TR-x-icu")     AS lower_turkce,
       initcap('IŞIK')                         AS initcap_varsayilan,
       initcap('IŞIK' COLLATE "tr-TR-x-icu")   AS initcap_turkce;

-- @example uzunluk
SELECT length('Ayşe')        AS karakter,
       octet_length('Ayşe')  AS bayt,
       length('  ayşe ')     AS bosluklu,
       length(trim('  ayşe ')) AS kirpilmis;

-- @example alan-adi
SELECT split_part(lower(eposta), '@', 2) AS alan_adi,
       count(*)                          AS misafir
FROM misafir
GROUP BY 1
ORDER BY misafir DESC, alan_adi;

-- @example maskele
SELECT misafir_no,
       left(telefon, 4) || repeat('*', length(telefon) - 6) || right(telefon, 2) AS telefon
FROM misafir
ORDER BY misafir_no;

-- @example bicim
SELECT format('%s nolu odada %s gece, %s TL', lpad(oda::text, 4, '0'), gece, tutar) AS mesaj
FROM (VALUES (12, 3, 4500.00), (105, 1, 1650.00)) AS r(oda, gece, tutar);

-- @example parca
SELECT substring('MRT-2026-000123' FROM 5 FOR 4) AS yil,
       position('-' IN 'MRT-2026-000123')         AS ilk_tire,
       replace('MRT-2026-000123', '-', '')        AS tiresiz,
       ltrim(split_part('MRT-2026-000123', '-', 3), '0') AS sira;

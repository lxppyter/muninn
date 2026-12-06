-- 9.9 Date/Time Functions and Operators
-- Cüzdan: monthly reports, account age, recurring payments and login streaks.
-- The app shows Istanbul time; the server stores timestamptz.

-- @example kurulum
SET TIME ZONE 'Europe/Istanbul';
CREATE TABLE islemler (
  id     int PRIMARY KEY,
  hesap  text NOT NULL,
  tutar  numeric(10,2) NOT NULL,
  zaman  timestamptz NOT NULL
);
INSERT INTO islemler VALUES
  (1, 'Ayla',  250.00, '2026-11-03 09:15+03'),
  (2, 'Burak', 120.50, '2026-11-14 18:40+03'),
  (3, 'Ayla',   80.00, '2026-11-30 23:50+03'),
  (4, 'Cem',   400.00, '2026-12-01 00:20+03'),
  (5, 'Burak',  60.00, '2026-12-02 12:00+03'),
  (6, 'Ayla',  310.00, '2026-12-05 21:05+03');
SELECT * FROM islemler ORDER BY zaman;

-- @example date-trunc
SELECT date_trunc('month', zaman) AS ay, count(*), sum(tutar)
FROM islemler
GROUP BY 1
ORDER BY 1;

-- @example saat-dilimi
SELECT id, zaman,
       date_trunc('month', zaman)                     AS istanbul_ayi,
       date_trunc('month', zaman AT TIME ZONE 'UTC')  AS utc_ayi
FROM islemler
WHERE id IN (3, 4);

-- @example extract
SELECT id, zaman,
       extract(isodow FROM zaman) AS hafta_gunu,
       extract(hour   FROM zaman) AS saat
FROM islemler
ORDER BY zaman;

-- @example aritmetik
SELECT date '2026-12-06' + 30                       AS otuz_gun_sonra,
       date '2026-12-31' - date '2026-12-06'        AS kalan_gun,
       timestamptz '2026-12-05 21:05+03'
         - timestamptz '2026-12-01 00:20+03'        AS gecen_sure,
       timestamptz '2026-12-06 10:00+03' + interval '90 minutes' AS bitis;

-- @example ay-sonu
SELECT d                          AS odeme,
       d + interval '1 month'     AS sonraki,
       d + interval '2 months'    AS ondan_sonraki,
       (d + interval '1 month') + interval '1 month' AS zincirleme
FROM (VALUES (date '2026-01-31')) AS t(d);

-- @example yas
CREATE TABLE hesaplar (ad text PRIMARY KEY, acilis date NOT NULL);
INSERT INTO hesaplar VALUES
  ('Ayla',  '2024-03-15'),
  ('Burak', '2026-02-28'),
  ('Cem',   '2025-12-07');
SELECT ad, acilis,
       age(date '2026-12-06', acilis)             AS hesap_yasi,
       date '2026-12-06' - acilis                 AS gun,
       extract(year FROM age(date '2026-12-06', acilis)) AS tam_yil
FROM hesaplar
ORDER BY acilis;

-- @example now-clock
CREATE TEMP TABLE an AS SELECT now() AS n, clock_timestamp() AS c;
SELECT pg_sleep(0.2);
SELECT now() = n                                     AS now_degismedi,
       clock_timestamp() - c > interval '0.1 second' AS saat_ilerledi
FROM an;

-- @example bos-gunler
SELECT g::date              AS gun,
       count(i.id)          AS islem,
       coalesce(sum(i.tutar), 0) AS toplam
FROM generate_series(date '2026-11-29', date '2026-12-05', interval '1 day') AS g
LEFT JOIN islemler AS i
       ON i.zaman >= g AND i.zaman < g + interval '1 day'
GROUP BY g
ORDER BY g;

-- @example ardisik
CREATE TABLE girisler (hesap text, gun date, PRIMARY KEY (hesap, gun));
INSERT INTO girisler VALUES
  ('Ayla', '2026-12-01'), ('Ayla', '2026-12-02'), ('Ayla', '2026-12-03'),
  ('Ayla', '2026-12-05'), ('Ayla', '2026-12-06'),
  ('Cem',  '2026-12-02'), ('Cem',  '2026-12-04');
SELECT hesap, min(gun) AS baslangic, max(gun) AS bitis, count(*) AS seri
FROM (SELECT hesap, gun,
             gun - row_number() OVER (PARTITION BY hesap ORDER BY gun)::int AS grup
      FROM girisler) AS t
GROUP BY hesap, grup
ORDER BY hesap, baslangic;

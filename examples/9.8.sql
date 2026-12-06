-- 9.8 Data Type Formatting Functions
-- Patili Veteriner: appointment reminders and receipts need dates and amounts
-- in the format people in Türkiye read; files from the old system arrive as
-- dd.mm.yyyy text.

-- @example tarih
SET TIME ZONE 'Europe/Istanbul';
SELECT to_char(timestamptz '2026-12-07 14:05+03', 'DD.MM.YYYY HH24:MI') AS randevu,
       to_char(timestamptz '2026-12-07 14:05+03', 'YYYY-"Q"Q, "hafta" IW')  AS ceyrek_hafta;

-- @example mm-mi
SELECT to_char(timestamptz '2026-12-07 14:05+03', 'DD.MM.YYYY HH:MM')   AS yanlis,
       to_char(timestamptz '2026-12-07 14:05+03', 'DD.MM.YYYY HH24:MI') AS dogru;

-- @example sayi
SELECT to_char(1234567.5, '9G999G999D00')    AS bosluklu,
       to_char(1234567.5, 'FM9G999G999D00')  AS fm_ile,
       to_char(0.5, 'FM0.00')                AS sifirli;

-- @example turkce-sayi
SHOW lc_numeric;
SELECT translate(to_char(1234567.5, 'FM9G999G999D00'), ',.', '.,') || ' TL' AS fis_tutari;

-- @example metinden-tarih
SELECT to_date('07.12.2026', 'DD.MM.YYYY')                       AS tarih,
       to_timestamp('07.12.2026 14:05', 'DD.MM.YYYY HH24:MI')     AS an;

-- @example gecersiz-tarih error
SELECT to_date('31.02.2026', 'DD.MM.YYYY');

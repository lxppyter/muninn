-- 8.5 Date/Time Types
-- Martı Otel: check-in days, the moment a payment was made, and the length
-- of a stay. Guests pay from different time zones.

-- @example kurulum
SET TIME ZONE 'Europe/Istanbul';
CREATE TABLE odeme (
    odeme_no     integer PRIMARY KEY,
    giris        date NOT NULL,
    an           timestamptz NOT NULL,
    an_dilimsiz  timestamp NOT NULL
);
INSERT INTO odeme VALUES
    (1, '2026-12-20', '2026-12-20 14:00:00+03', '2026-12-20 14:00:00+03'),
    (2, '2026-12-22', '2026-12-21 09:30:00-05', '2026-12-21 09:30:00-05');

-- ===== Which type? =====

-- @example boyut
SELECT pg_column_size(giris)            AS "date",
       pg_column_size(an)               AS "timestamptz",
       pg_column_size(an_dilimsiz)      AS "timestamp",
       pg_column_size('3 days'::interval) AS "interval"
FROM odeme WHERE odeme_no = 1;

-- ===== timestamptz vs timestamp =====

-- @example istanbul
SELECT odeme_no, an, an_dilimsiz FROM odeme ORDER BY odeme_no;

-- @example tokyo
SET TIME ZONE 'Asia/Tokyo';
SELECT odeme_no, an, an_dilimsiz FROM odeme ORDER BY odeme_no;

-- @example at-time-zone
SET TIME ZONE 'Europe/Istanbul';
SELECT odeme_no, an AT TIME ZONE 'America/New_York' AS new_york_saati
FROM odeme ORDER BY odeme_no;

-- ===== Input format =====

-- @example datestyle-mdy
SHOW DateStyle;
SELECT '05.12.2026'::date AS tarih;

-- @example datestyle-dmy
SET DateStyle = 'ISO, DMY';
SELECT '05.12.2026'::date AS tarih;

-- @example iso
SELECT '2026-12-05'::date AS tarih;

-- ===== Arithmetic =====

-- @example tarih-hesap
SELECT '2026-12-20'::date + 3          AS uc_gun_sonra,
       '2026-12-31'::date - '2026-12-20'::date AS gun_farki,
       '2026-12-20 14:00'::timestamp - '2026-12-18 09:30'::timestamp AS sure;

-- @example ay-sonu
SELECT '2026-01-31'::date + interval '1 month' AS bir_ay_sonra,
       '2026-01-31'::date + interval '1 month' - interval '1 month' AS geri;

-- @example gecersiz error
SELECT '2026-02-29'::date;

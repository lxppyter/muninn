-- 8.17 Range Types
-- Patili Veteriner: a vet cannot have two appointments at the same time.
-- Each appointment is one tstzrange; an exclusion constraint forbids overlaps.

-- @example kurulum
SET TIME ZONE 'Europe/Istanbul';
CREATE EXTENSION btree_gist;
CREATE TABLE randevu (
    randevu_no  integer PRIMARY KEY,
    hekim       text NOT NULL,
    hasta       text NOT NULL,
    zaman       tstzrange NOT NULL,
    EXCLUDE USING gist (hekim WITH =, zaman WITH &&)
);
INSERT INTO randevu VALUES
    (1, 'Dr. Aras', 'Pamuk',   '[2026-12-07 10:00, 2026-12-07 10:30)'),
    (2, 'Dr. Aras', 'Karabaş', '[2026-12-07 11:00, 2026-12-07 12:00)'),
    (3, 'Dr. Selin', 'Limon',  '[2026-12-07 10:00, 2026-12-07 10:45)');

-- @example icerir
SELECT hekim, hasta
FROM randevu
WHERE zaman @> '2026-12-07 10:15'::timestamptz
ORDER BY hekim;

-- @example cakisma-hata error
INSERT INTO randevu VALUES
    (4, 'Dr. Aras', 'Duman', '[2026-12-07 10:15, 2026-12-07 10:45)');

-- @example ard-arda
INSERT INTO randevu VALUES
    (5, 'Dr. Aras', 'Duman', '[2026-12-07 10:30, 2026-12-07 11:00)');
SELECT randevu_no, hasta, lower(zaman) AS baslangic, upper(zaman) AS bitis
FROM randevu WHERE hekim = 'Dr. Aras'
ORDER BY lower(zaman);

-- @example sinirlar
SELECT '[1,5)'::int4range @> 5 AS bes_icinde_mi,
       '[1,5]'::int4range      AS kapali_yazilan,
       '[1,5)'::int4range && '[5,9)'::int4range AS ortusur_mu;

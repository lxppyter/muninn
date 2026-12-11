-- 39.3 Materialized Views
-- Veteriner: monthly revenue per species is read all day but computed from
-- 200,000 visits. A materialized view stores the result; it goes stale
-- until REFRESH; it cannot be updated directly; CONCURRENTLY needs a
-- unique index.

-- @example kurulum
CREATE TABLE muayeneler (
  id     int PRIMARY KEY,
  tur    text NOT NULL,
  tarih  date NOT NULL,
  ucret  numeric(8,2) NOT NULL
);
INSERT INTO muayeneler
SELECT g,
       (ARRAY['kedi', 'köpek', 'kuş'])[g % 3 + 1],
       date '2026-01-01' + (g % 150),
       200 + (g % 7) * 50
FROM generate_series(1, 200000) AS g;
ANALYZE muayeneler;

-- @example olustur
CREATE MATERIALIZED VIEW aylik_ciro AS
SELECT date_trunc('month', tarih)::date AS ay, tur, count(*) AS muayene, sum(ucret) AS ciro
FROM muayeneler
GROUP BY 1, 2;

CREATE UNIQUE INDEX ON aylik_ciro (ay, tur);

SELECT * FROM aylik_ciro WHERE ay = '2026-05-01' ORDER BY tur;

-- @example bayat
INSERT INTO muayeneler VALUES (200001, 'kuş', '2026-05-30', 5000);

SELECT ciro AS matview FROM aylik_ciro WHERE ay = '2026-05-01' AND tur = 'kuş';
SELECT sum(ucret) AS tablo FROM muayeneler
WHERE tarih >= '2026-05-01' AND tarih < '2026-06-01' AND tur = 'kuş';

REFRESH MATERIALIZED VIEW aylik_ciro;
SELECT ciro AS yenilendi FROM aylik_ciro WHERE ay = '2026-05-01' AND tur = 'kuş';

-- @example dogrudan error
UPDATE aylik_ciro SET ciro = 0 WHERE ay = '2026-05-01';

-- @example concurrently-index error
CREATE MATERIALIZED VIEW tur_sayilari AS
SELECT tur, count(*) AS muayene FROM muayeneler GROUP BY tur;

REFRESH MATERIALIZED VIEW CONCURRENTLY tur_sayilari;

-- @example concurrently
REFRESH MATERIALIZED VIEW CONCURRENTLY aylik_ciro;
SELECT count(*) AS satir FROM aylik_ciro;

-- @example no-data error
CREATE MATERIALIZED VIEW gelecek_rapor AS
SELECT tur, avg(ucret) AS ortalama FROM muayeneler GROUP BY tur
WITH NO DATA;

SELECT * FROM gelecek_rapor;

-- @example katalog
SELECT matviewname AS ad, ispopulated AS dolu, hasindexes AS indeksli
FROM pg_matviews ORDER BY matviewname;

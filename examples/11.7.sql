-- 11.7 Indexes on Expressions
-- Hızlı Kargo: customers search by e-mail in any case, the daily report
-- groups by Istanbul day, and the city lives inside a jsonb column.

-- @example kurulum
SET max_parallel_workers_per_gather = 0;
SET TIME ZONE 'Europe/Istanbul';
CREATE TABLE gonderiler (
  id           int PRIMARY KEY,
  alici_email  text NOT NULL,
  olusturma    timestamptz NOT NULL,
  detay        jsonb NOT NULL
);
INSERT INTO gonderiler
SELECT g,
       CASE g % 3 WHEN 0 THEN 'musteri' || g || '@ornek.com'
                  WHEN 1 THEN 'Musteri' || g || '@Ornek.com'
                  ELSE 'MUSTERI' || g || '@ORNEK.COM' END,
       timestamptz '2026-01-01 00:00+03' + g * interval '5 minutes',
       jsonb_build_object('il', (ARRAY['İstanbul','Ankara','İzmir','Bursa','Antalya'])[g % 5 + 1],
                          'desi', g % 40)
FROM generate_series(1, 100000) AS g;
CREATE INDEX gonderiler_email ON gonderiler (alici_email);
ANALYZE gonderiler;
SELECT id, alici_email, olusturma, detay FROM gonderiler WHERE id IN (4241, 4242) ORDER BY id;

-- @example kolon-indeksi
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT id FROM gonderiler WHERE lower(alici_email) = 'musteri4242@ornek.com';

-- @example ifade-indeksi
CREATE INDEX gonderiler_email_lower ON gonderiler (lower(alici_email));
ANALYZE gonderiler;
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT id FROM gonderiler WHERE lower(alici_email) = 'musteri4242@ornek.com';

-- @example ifade-farkli
EXPLAIN (COSTS OFF)
SELECT id FROM gonderiler WHERE alici_email ILIKE 'musteri4242@ornek.com';

-- @example immutable error
CREATE INDEX gonderiler_gun ON gonderiler ((olusturma::date));

-- @example immutable-dogru
CREATE INDEX gonderiler_gun ON gonderiler (((olusturma AT TIME ZONE 'Europe/Istanbul')::date));
ANALYZE gonderiler;
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT count(*) FROM gonderiler
WHERE (olusturma AT TIME ZONE 'Europe/Istanbul')::date = '2026-03-02';

-- @example jsonb
CREATE INDEX gonderiler_il ON gonderiler ((detay ->> 'il'));
ANALYZE gonderiler;
EXPLAIN (COSTS OFF)
SELECT count(*) FROM gonderiler WHERE detay ->> 'il' = 'Bursa';
SELECT count(*) FROM gonderiler WHERE detay ->> 'il' = 'Bursa';

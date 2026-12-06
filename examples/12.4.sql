-- 12.4 Additional Features (Full Text Search)
-- Cüzdan: users search their own transactions by the description they
-- typed. The app adds filters, understands synonyms and keeps the index small.

-- @example kurulum
CREATE TABLE islemler (
  id       int PRIMARY KEY,
  aciklama text NOT NULL,
  arama    tsvector GENERATED ALWAYS AS (to_tsvector('simple', aciklama)) STORED
);
INSERT INTO islemler (id, aciklama) VALUES
  (1, 'Mahalle bakkalı ekmek süt'),
  (2, 'Süpermarket haftalık alışveriş'),
  (3, 'Elektrik faturası ocak'),
  (4, 'Su faturası ocak'),
  (5, 'Doğalgaz faturası şubat'),
  (6, 'Otobüs kartı dolum'),
  (7, 'Taksi havalimanı'),
  (8, 'Market alışveriş meyve sebze'),
  (9, 'Kart aidatı iade'),
  (10, 'Otobüs bileti Ankara');
SELECT id, arama FROM islemler WHERE id IN (6, 9) ORDER BY id;

-- @example ts-stat
SELECT word AS kelime, ndoc AS islem_sayisi, nentry AS toplam
FROM ts_stat('SELECT arama FROM islemler')
ORDER BY ndoc DESC, word
LIMIT 5;

-- @example sorgu-birlestirme
SELECT to_tsquery('simple', 'faturası') && to_tsquery('simple', 'elektrik | su') AS sorgu,
       array_agg(id ORDER BY id) AS islemler
FROM islemler
WHERE arama @@ (to_tsquery('simple', 'faturası') && to_tsquery('simple', 'elektrik | su'));

-- @example olumsuz
SELECT array_agg(id ORDER BY id) AS islemler
FROM islemler
WHERE arama @@ (to_tsquery('simple', 'faturası') && !! to_tsquery('simple', 'ocak'));

-- @example esanlam-kurulum
CREATE TABLE esanlamlar (kelime tsquery PRIMARY KEY, yerine tsquery NOT NULL);
INSERT INTO esanlamlar VALUES
  (to_tsquery('simple', 'market'), to_tsquery('simple', 'market | süpermarket | bakkalı'));
SELECT * FROM esanlamlar;

-- @example esanlam
SELECT ts_rewrite(to_tsquery('simple', 'market'), 'SELECT kelime, yerine FROM esanlamlar') AS sorgu,
       (SELECT array_agg(id ORDER BY id) FROM islemler
        WHERE arama @@ to_tsquery('simple', 'market')) AS esanlamsiz,
       (SELECT array_agg(id ORDER BY id) FROM islemler
        WHERE arama @@ ts_rewrite(to_tsquery('simple', 'market'),
                                  'SELECT kelime, yerine FROM esanlamlar')) AS esanlamli;

-- @example strip
SELECT arama, strip(arama) AS soyulmus,
       pg_column_size(arama) AS bayt, pg_column_size(strip(arama)) AS soyulmus_bayt
FROM islemler WHERE id = 6;

-- @example strip-kalip
SELECT q AS sorgu,
       arama @@ to_tsquery('simple', q)        AS tam,
       strip(arama) @@ to_tsquery('simple', q) AS soyulmus
FROM islemler, (VALUES ('otobüs & dolum'), ('otobüs <-> kartı'), ('kartı <-> otobüs')) AS s(q)
WHERE id = 6;

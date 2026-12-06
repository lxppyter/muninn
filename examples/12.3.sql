-- 12.3 Controlling Text Search
-- Sayfa kitapçısı: customers search books by words. Results must come in
-- a sensible order (best match first) with a short snippet under each.

-- @example kurulum
CREATE TABLE kitaplar (
  id       int PRIMARY KEY,
  ad       text NOT NULL,
  aciklama text NOT NULL
);
INSERT INTO kitaplar VALUES
  (1, 'Deniz Feneri',   'Bir adada yalnız yaşayan bekçinin hikâyesi. Fırtınalı gecelerde ışığı hiç sönmez.'),
  (2, 'Kıyı Kasabası',  'Küçük bir kasabanın hikâyesi. Deniz her sabah farklı, deniz her akşam sessiz. Balıkçılar her gün açılır, deniz onları bekler.'),
  (3, 'Mavi Yolculuk',  'Teknede geçen bir yaz: deniz, güneş ve eski dostlar.'),
  (4, 'Dağ Evi',        'Karlı bir dağ köyünde geçen uzun bir kış.'),
  (5, 'Liman Günlüğü',  'Bir liman şehrinde geçen anılar. Sayfalardan deniz kokusu taşar; feneri gören her gemi eve döner.'),
  (6, 'Şehir Işıkları', 'Kalabalık bir şehirde kaybolan bir genç.');
SELECT count(*) FROM kitaplar;

-- @example sorgular
SELECT plainto_tsquery('simple', 'deniz feneri')      AS plainto,
       phraseto_tsquery('simple', 'deniz feneri')     AS phraseto,
       websearch_to_tsquery('simple', '"deniz feneri"') AS websearch;

-- @example agirliksiz
SELECT ad, round(ts_rank(to_tsvector('simple', ad || ' ' || aciklama),
                         to_tsquery('simple', 'deniz'))::numeric, 4) AS puan
FROM kitaplar
WHERE to_tsvector('simple', ad || ' ' || aciklama) @@ to_tsquery('simple', 'deniz')
ORDER BY puan DESC, id;

-- @example setweight
SELECT setweight(to_tsvector('simple', 'Deniz Feneri'), 'A')
    || setweight(to_tsvector('simple', 'Bir adada yalnız yaşayan bekçi'), 'D') AS belge;

-- @example agirlikli
ALTER TABLE kitaplar ADD COLUMN arama tsvector GENERATED ALWAYS AS (
  setweight(to_tsvector('simple', ad), 'A') ||
  setweight(to_tsvector('simple', aciklama), 'D')
) STORED;
CREATE INDEX kitap_arama ON kitaplar USING gin (arama);
SELECT ad, round(ts_rank(arama, q)::numeric, 4) AS puan
FROM kitaplar, to_tsquery('simple', 'deniz') AS q
WHERE arama @@ q
ORDER BY puan DESC, id;

-- @example rank-cd
SELECT ad,
       round(ts_rank(arama, q)::numeric, 4)    AS ts_rank,
       round(ts_rank_cd(arama, q)::numeric, 4) AS ts_rank_cd
FROM kitaplar, to_tsquery('simple', 'deniz & feneri') AS q
WHERE arama @@ q
ORDER BY ts_rank_cd DESC, id;

-- @example headline
SELECT ad,
       ts_headline('simple', aciklama, q,
                   'StartSel=«, StopSel=», MaxWords=8, MinWords=4') AS ozet
FROM (
  SELECT ad, aciklama, q, ts_rank(arama, q) AS puan
  FROM kitaplar, websearch_to_tsquery('simple', 'deniz') AS q
  WHERE arama @@ q
  ORDER BY puan DESC, id
  LIMIT 3
) AS en_iyiler
ORDER BY puan DESC, ad;

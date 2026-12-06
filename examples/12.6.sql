-- 12.6 Dictionaries (with the configuration example of 12.7)
-- Hızlı Kargo: customer support messages. Customers often type without
-- Turkish letters ("gonderi hasarli") or in capitals ("IĞDIR").

-- @example kurulum
CREATE TABLE destek_mesajlari (
  id    int PRIMARY KEY,
  metin text NOT NULL
);
INSERT INTO destek_mesajlari VALUES
  (1, 'Gönderim hasarlı geldi, kutu ezilmiş.'),
  (2, 'Kargom IĞDIR şubesinde bekliyor.'),
  (3, 'Kurye için adres tarifi: şehir merkezi, okulun karşısı.'),
  (4, 'Paket çok geç geldi ve içindeki bardak kırık.'),
  (5, 'Iğdır teslimatı ne zaman yapılacak?');
SELECT count(*) FROM destek_mesajlari;

-- @example sorun
SELECT q AS arama, array_agg(id ORDER BY id) AS bulunan
FROM (VALUES ('hasarli'), ('ığdır'), ('kirik')) AS s(q)
LEFT JOIN destek_mesajlari ON to_tsvector('simple', metin) @@ to_tsquery('simple', q)
GROUP BY q ORDER BY q;

-- @example kucuk-harf
SELECT to_tsvector('simple', 'IĞDIR') AS buyuk, to_tsvector('simple', 'Iğdır') AS normal;

-- @example lexize
SELECT ts_lexize('turkish_stem', 'kargolar') AS kok,
       ts_lexize('turkish_stem', 've')       AS durdurma,
       ts_lexize('simple', 'Kargo')          AS basit;

-- @example sozlukler
CREATE EXTENSION unaccent;
CREATE TEXT SEARCH DICTIONARY tr_durdurma (
  TEMPLATE = simple, STOPWORDS = turkish, ACCEPT = false
);
SELECT ts_lexize('tr_durdurma', 'için') AS durdurma,
       ts_lexize('tr_durdurma', 'kargo') AS bilinmiyor,
       ts_lexize('unaccent', 'IĞDIR') AS unaccent;

-- @example yapilandirma
CREATE TEXT SEARCH CONFIGURATION tr_arama (COPY = simple);
ALTER TEXT SEARCH CONFIGURATION tr_arama
  ALTER MAPPING FOR word, hword, hword_part, asciiword, asciihword, hword_asciipart
  WITH tr_durdurma, unaccent, simple;
SELECT to_tsvector('tr_arama', 'Paket çok geç geldi ve içindeki bardak kırık.') AS belge;

-- @example cozum
SELECT q AS arama, array_agg(id ORDER BY id) AS bulunan
FROM (VALUES ('hasarli'), ('ığdır'), ('kirik')) AS s(q)
LEFT JOIN destek_mesajlari ON to_tsvector('tr_arama', metin) @@ to_tsquery('tr_arama', q)
GROUP BY q ORDER BY q;

-- @example uretilen
ALTER TABLE destek_mesajlari ADD COLUMN arama tsvector
  GENERATED ALWAYS AS (to_tsvector('tr_arama', metin)) STORED;
CREATE INDEX destek_arama ON destek_mesajlari USING gin (arama);
SELECT id, arama FROM destek_mesajlari WHERE arama @@ websearch_to_tsquery('tr_arama', 'Igdir');

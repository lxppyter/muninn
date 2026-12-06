-- 12.8 Testing and Debugging Text Search
-- Patili Veteriner: the 12.1 mystery. Why does the turkish configuration
-- not find "Aşılar" when we search "aşı"? ts_debug shows every step.

-- @example belge
SELECT alias AS tur, token AS parca, dictionaries AS sozlukler, lexemes AS sozcuk
FROM ts_debug('turkish', 'Karma aşısı yapıldı, aşılar tamam.');

-- @example sorgu
SELECT token AS parca, dictionary AS sozluk, lexemes AS sozcuk
FROM ts_debug('turkish', 'aşı');

-- @example turler
SELECT alias AS tur, description AS aciklama, token AS parca
FROM ts_debug('simple', 'Dr. Ayşe ayse@patili.vet 2026-03-02 kuduz-aşısı 12.5 mg')
WHERE alias <> 'blank';

-- @example lexize
SELECT w AS kelime, ts_lexize('turkish_stem', w) AS sozcuk
FROM unnest(ARRAY['aşı', 'aşısı', 'aşılar', 'aşıları']) AS w;

-- @example yalniz-durdurma
SELECT to_tsquery('turkish', 'için & ve') AS sorgu,
       numnode(to_tsquery('turkish', 'için & ve')) AS dugum,
       to_tsvector('turkish', 'için ve kedi') @@ to_tsquery('turkish', 'için & ve') AS eslesti;

-- @example numnode
SELECT q AS arama, numnode(websearch_to_tsquery('turkish', q)) AS dugum
FROM (VALUES ('ve'), ('için ve'), ('bir'), ('kuduz aşısı')) AS s(q);

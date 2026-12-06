-- 12.1 Introduction (Full Text Search)
-- Patili Veteriner: vets write free-text examination notes. Reception
-- wants to search them by words: "aşı", "kusma", "tüy dökülmesi".

-- @example kurulum
CREATE TABLE muayene_notlari (
  id    int PRIMARY KEY,
  hasta text NOT NULL,
  not_  text NOT NULL
);
INSERT INTO muayene_notlari VALUES
  (1, 'Pamuk',  'Karma aşısı yapıldı. Genel durumu iyi.'),
  (2, 'Duman',  'Kaşıntı şikâyeti var, kulaklar temizlendi.'),
  (3, 'Zeytin', 'İki gündür kusuyor, iştahı yok. Serum verildi.'),
  (4, 'Paşa',   'Tüy dökülmesi ve kaşıntı. Aşılar tamam.'),
  (5, 'Boncuk', 'Kuduz aşısı yapıldı, bir sonraki aşı martta.'),
  (6, 'Tarçın', 'Dökülmesi azalan tüy için vitamin önerildi.'),
  (7, 'Fıstık', 'Kusma yok, kontrol için geldi.');
SELECT count(*) FROM muayene_notlari;

-- @example like
SELECT id, hasta, not_ FROM muayene_notlari
WHERE not_ ILIKE '%aşı%'
ORDER BY id;

-- @example tsvector
SELECT to_tsvector('simple', 'Tüy dökülmesi ve kaşıntı. Aşılar tamam.') AS belge;

-- @example tsquery
SELECT to_tsquery('simple', 'Aşı & Kaşıntı') AS sorgu;

-- @example eslesme
SELECT id, hasta, not_ FROM muayene_notlari
WHERE to_tsvector('simple', not_) @@ to_tsquery('simple', 'aşı')
ORDER BY id;

-- @example onek
SELECT id, hasta, not_ FROM muayene_notlari
WHERE to_tsvector('simple', not_) @@ to_tsquery('simple', 'aşı:*')
ORDER BY id;

-- @example operatorler
SELECT q AS sorgu, array_agg(id ORDER BY id) AS notlar
FROM (VALUES ('aşı:* & kuduz'), ('kusma | kusuyor'), ('kaşıntı & !tüy'),
             ('tüy <-> dökülmesi'), ('tüy & dökülmesi')) AS s(q)
LEFT JOIN muayene_notlari
  ON to_tsvector('simple', not_) @@ to_tsquery('simple', q)
GROUP BY q
ORDER BY q;

-- @example websearch
SELECT websearch_to_tsquery('simple', 'kaşıntı -tüy') AS sorgu1,
       websearch_to_tsquery('simple', '"tüy dökülmesi" or kusma') AS sorgu2;

-- @example yapilandirma
SHOW default_text_search_config;
SELECT to_tsvector('Kuduz aşısı yapıldı') AS varsayilan,
       to_tsvector('turkish', 'Kuduz aşısı yapıldı') AS turkce,
       to_tsvector('simple', 'Kuduz aşısı yapıldı') AS basit;

-- @example turkce
SELECT to_tsvector('turkish', 'Karma aşısı yapıldı. Aşılar tamam.') AS belge,
       to_tsquery('turkish', 'aşı') AS sorgu,
       to_tsvector('turkish', 'Karma aşısı yapıldı. Aşılar tamam.')
         @@ to_tsquery('turkish', 'aşı') AS eslesti;

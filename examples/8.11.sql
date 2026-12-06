-- 8.11 Text Search Types
-- Sayfa kitapçısı: searching book descriptions by word, not by exact text.

-- @example vektor
SELECT to_tsvector('turkish', 'Kitaplar raflarda okuyucularını bekliyor') AS belge;

-- @example eslesme
SELECT 'Kitaplar raflarda okuyucularını bekliyor' LIKE '%kitap%' AS like_sonucu,
       to_tsvector('turkish', 'Kitaplar raflarda okuyucularını bekliyor')
         @@ to_tsquery('turkish', 'kitap & raf') AS arama_sonucu;

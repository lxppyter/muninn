-- 8.6 Boolean Type
-- Sayfa kitapçısı: is a book in stock, is it on sale? Yes, no, and for
-- sale sometimes "not decided yet" (NULL).

-- @example kurulum
CREATE TABLE kitap (
    kitap_id    integer PRIMARY KEY,
    baslik      text NOT NULL,
    stokta      boolean NOT NULL DEFAULT true,
    indirimde   boolean
);
INSERT INTO kitap VALUES
    (1, 'Kürk Mantolu Madonna', true,  true),
    (2, 'İnce Memed',           false, false),
    (3, 'Tutunamayanlar',       true,  NULL),
    (4, 'Huzur',                true,  false);

-- @example girisler
SELECT 'yes'::boolean AS yes, 'on'::boolean AS "on", '1'::boolean AS "1",
       't'::boolean AS t, 'off'::boolean AS "off", 'n'::boolean AS n;

-- @example gecersiz error
SELECT 'evet'::boolean;

-- @example where
SELECT baslik FROM kitap WHERE stokta AND indirimde;

-- @example not-null
SELECT count(*) FILTER (WHERE NOT indirimde)          AS not_indirimde,
       count(*) FILTER (WHERE indirimde IS NOT TRUE)  AS is_not_true
FROM kitap;

-- @example siralama
SELECT baslik, indirimde FROM kitap ORDER BY indirimde, kitap_id;

-- @example boyut
SELECT pg_column_size(stokta) AS bayt FROM kitap WHERE kitap_id = 1;

-- 7.6 LIMIT and OFFSET
-- Sayfa kitapçısı: the bestseller list on the web site, three books per
-- page. Only part of the result is wanted.

-- @example kurulum
CREATE TABLE kitap (
    kitap_id  integer PRIMARY KEY,
    baslik    text NOT NULL,
    yazar     text NOT NULL,
    satis     integer NOT NULL
);
INSERT INTO kitap VALUES
    (1, 'Kürk Mantolu Madonna',        'Sabahattin Ali',     120),
    (2, 'İnce Memed',                  'Yaşar Kemal',         95),
    (3, 'Tutunamayanlar',              'Oğuz Atay',           80),
    (4, 'Saatleri Ayarlama Enstitüsü', 'Ahmet Hamdi Tanpınar', 80),
    (5, 'Huzur',                       'Ahmet Hamdi Tanpınar', 60),
    (6, 'Aylak Adam',                  'Yusuf Atılgan',       45),
    (7, 'Benim Adım Kırmızı',          'Orhan Pamuk',         70),
    (8, 'Çalıkuşu',                    'Reşat Nuri Güntekin', 30);

-- ===== LIMIT and OFFSET =====

-- @example limit
SELECT kitap_id, baslik, satis FROM kitap
ORDER BY satis DESC, kitap_id DESC
LIMIT 3;

-- @example sayfa-2
SELECT kitap_id, baslik, satis FROM kitap
ORDER BY satis DESC, kitap_id DESC
LIMIT 3 OFFSET 3;

-- @example sayfa-3
SELECT kitap_id, baslik, satis FROM kitap
ORDER BY satis DESC, kitap_id DESC
LIMIT 3 OFFSET 6;

-- @example yalniz-offset
SELECT kitap_id, baslik, satis FROM kitap
ORDER BY satis DESC, kitap_id DESC
OFFSET 6;

-- @example limit-null
SELECT count(*) FROM (
    SELECT kitap_id FROM kitap ORDER BY kitap_id LIMIT NULL
) t;

-- @example limit-sifir
SELECT kitap_id, baslik, satis FROM kitap LIMIT 0;

-- @example negatif-hata error
SELECT kitap_id FROM kitap ORDER BY kitap_id LIMIT -1;

-- ===== FETCH FIRST =====

-- @example fetch-first
SELECT kitap_id, baslik, satis FROM kitap
ORDER BY satis DESC
FETCH FIRST 3 ROWS ONLY;

-- @example with-ties
SELECT kitap_id, baslik, satis FROM kitap
ORDER BY satis DESC
FETCH FIRST 3 ROWS WITH TIES;

-- @example with-ties-hata error
SELECT kitap_id, baslik, satis FROM kitap
FETCH FIRST 3 ROWS WITH TIES;

-- ===== Keyset pagination =====

-- @example keyset
SELECT kitap_id, baslik, satis FROM kitap
WHERE (satis, kitap_id) < (80, 4)
ORDER BY satis DESC, kitap_id DESC
LIMIT 3;

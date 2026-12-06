-- 11.10 Operator Classes and Operator Families
-- Sayfa kitapçısı: the title column uses Turkish (ICU) collation so titles
-- sort the Turkish way. Customers search titles by their first letters.

-- @example kurulum
SET max_parallel_workers_per_gather = 0;
CREATE TABLE kitaplar (
  id     bigint PRIMARY KEY,
  baslik text COLLATE "tr-TR-x-icu" NOT NULL
);
INSERT INTO kitaplar
SELECT g,
       (ARRAY['Çalıkuşu','Kar','Saatleri Ayarlama Enstitüsü','İnce Memed','Tutunamayanlar',
              'Kuyucaklı Yusuf','Aylak Adam','Sinekli Bakkal','Yaban','Ölü Ozanlar'])[1 + g % 10]
       || ' ' || g
FROM generate_series(1, 200000) AS g;
CREATE INDEX kitap_baslik ON kitaplar (baslik);
ANALYZE kitaplar;
SELECT count(*) FROM kitaplar;

-- @example like-normal
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT id, baslik FROM kitaplar WHERE baslik LIKE 'Kar 1234%';

-- @example esitlik-normal
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT id FROM kitaplar WHERE baslik = 'Kar 1231';

-- @example pattern-ops
CREATE INDEX kitap_baslik_desen ON kitaplar (baslik text_pattern_ops);
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT id, baslik FROM kitaplar WHERE baslik LIKE 'Kar 1234%';

-- @example siralama
DROP INDEX kitap_baslik;
EXPLAIN (COSTS OFF)
SELECT id, baslik FROM kitaplar ORDER BY baslik LIMIT 5;

-- @example siniflar
SELECT am.amname AS yontem, opc.opcname AS sinif, opc.opcdefault AS varsayilan
FROM pg_opclass opc
JOIN pg_am am ON am.oid = opc.opcmethod
WHERE opc.opcintype = 'text'::regtype
ORDER BY am.amname, opc.opcname;

-- 10.4 Type Conversion: Value Storage
-- Sayfa kitapçısı: books come from a supplier file with more decimals,
-- longer codes and numbers where text is expected.

-- @example kurulum
CREATE TABLE kitaplar (
  kod    varchar(8) PRIMARY KEY,
  ad     text NOT NULL,
  fiyat  numeric(7,2) NOT NULL,
  stok   integer NOT NULL,
  raf    char(4)
);
INSERT INTO kitaplar VALUES ('SY-001', 'Nutuk', 279.999, 12.6, 'A1');
SELECT kod, fiyat, stok, raf, length(raf) AS raf_uzunluk, octet_length(raf) AS raf_bayt
FROM kitaplar;

-- @example sayi-metne
INSERT INTO kitaplar VALUES (12345, 'Kozmos', 240, 8, 'B2');
SELECT kod, pg_typeof(kod) FROM kitaplar WHERE ad = 'Kozmos';

-- @example metin-sayiya error
INSERT INTO kitaplar VALUES ('SY-003', 'Sapiens', '390,00', 4, 'C1');

-- @example uzun error
INSERT INTO kitaplar VALUES ('SY-2026-004', 'Suç ve Ceza', 320, 0, 'A2');

-- @example kirpma
SELECT 'SY-2026-004'::varchar(8) AS cast_ile;

-- @example tasma error
INSERT INTO kitaplar VALUES ('SY-005', 'Ansiklopedi Seti', 125000, 1, 'D1');

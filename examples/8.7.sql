-- 8.7 Enumerated Types
-- Hızlı Kargo: a shipment moves through a fixed, ordered set of states.

-- @example kurulum
CREATE TYPE gonderi_durumu AS ENUM ('hazirlaniyor', 'yolda', 'dagitimda', 'teslim');
CREATE TABLE gonderi (
    gonderi_no  integer PRIMARY KEY,
    durum       gonderi_durumu NOT NULL
);
INSERT INTO gonderi VALUES (1, 'teslim'), (2, 'hazirlaniyor'), (3, 'dagitimda'), (4, 'yolda');

-- @example gecersiz error
INSERT INTO gonderi VALUES (5, 'kayip');

-- @example siralama
SELECT gonderi_no, durum FROM gonderi ORDER BY durum;

-- @example karsilastirma
SELECT gonderi_no, durum FROM gonderi WHERE durum < 'dagitimda' ORDER BY durum;

-- @example ayni-islem-hata error
BEGIN;
ALTER TYPE gonderi_durumu ADD VALUE 'iade';
INSERT INTO gonderi VALUES (5, 'iade');

-- @example geri-al
ROLLBACK;

-- @example deger-ekle
ALTER TYPE gonderi_durumu ADD VALUE 'gumrukte' BEFORE 'dagitimda';

-- @example deger-listesi
SELECT enum_range(NULL::gonderi_durumu);

-- @example katalog
SELECT enumlabel, enumsortorder
FROM pg_enum
WHERE enumtypid = 'gonderi_durumu'::regtype
ORDER BY enumsortorder;

-- @example silme-hata error
ALTER TYPE gonderi_durumu DROP VALUE 'gumrukte';

-- @example boyut
SELECT pg_column_size(durum) AS bayt FROM gonderi WHERE gonderi_no = 2;

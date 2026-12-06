-- 8.10 Bit String Types
-- Martı Otel: four room features packed into one bit(4) column.
-- Bit order: deniz manzarası, balkon, jakuzi, sigara içilebilir.

-- @example bayraklar
CREATE TABLE oda (
    oda_no    integer PRIMARY KEY,
    ozellik   bit(4) NOT NULL
);
INSERT INTO oda VALUES (101, B'1100'), (102, B'0110'), (103, B'1000');
SELECT oda_no, ozellik
FROM oda
WHERE ozellik & B'0100' = B'0100'
ORDER BY oda_no;

-- @example uzunluk-hata error
INSERT INTO oda VALUES (104, B'101');

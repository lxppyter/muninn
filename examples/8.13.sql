-- 8.13 XML Type
-- Cüzdan: e-invoices arrive from an outside system as XML. They are kept
-- as received and a few fields are read out of them.

-- @example kurulum
CREATE TABLE fatura (
    fatura_no  integer PRIMARY KEY,
    belge      xml NOT NULL
);
INSERT INTO fatura VALUES
    (1, '<fatura><satici>Martı Otel</satici><tutar para="TRY">2450.00</tutar></fatura>'),
    (2, '<fatura><satici>Sayfa Kitapçısı</satici><tutar para="TRY">385.50</tutar></fatura>');

-- @example xpath
SELECT fatura_no,
       (xpath('/fatura/satici/text()', belge))[1]::text AS satici,
       (xpath('/fatura/tutar/text()', belge))[1]::text::numeric AS tutar
FROM fatura ORDER BY fatura_no;

-- @example bozuk error
INSERT INTO fatura VALUES (3, '<fatura><satici>Hızlı Kargo</fatura>');

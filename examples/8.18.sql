-- 8.18 Domain Types
-- Cüzdan: an amount is always positive with two decimals, in payments,
-- refunds and transfers alike. The rule is written once, as a domain.

-- @example kurulum
CREATE DOMAIN tutar AS numeric(12,2) CHECK (VALUE > 0);
CREATE TABLE odeme (odeme_no integer PRIMARY KEY, miktar tutar NOT NULL);
CREATE TABLE iade  (iade_no  integer PRIMARY KEY, miktar tutar NOT NULL);
INSERT INTO odeme VALUES (1, 250.00), (2, 1200.50);
INSERT INTO iade VALUES (1, 49.999);
SELECT * FROM iade;

-- @example negatif-hata error
INSERT INTO iade VALUES (2, -50);

-- @example kural-ekle
ALTER DOMAIN tutar ADD CONSTRAINT tutar_ust_sinir CHECK (VALUE <= 100000);

-- @example ust-sinir-hata error
INSERT INTO odeme VALUES (3, 250000);

-- @example katalog
SELECT t.typname AS domain_adi,
       format_type(t.typbasetype, t.typtypmod) AS temel_tip,
       c.conname AS kisit,
       pg_get_constraintdef(c.oid) AS tanim
FROM pg_type t
JOIN pg_constraint c ON c.contypid = t.oid
WHERE t.typname = 'tutar'
ORDER BY c.conname;

-- @example not-null-dis-birlesim
CREATE DOMAIN zorunlu_metin AS text NOT NULL;
CREATE TABLE etiket (ad zorunlu_metin);
SELECT e.ad, pg_typeof(e.ad) AS tip, e.ad IS NULL AS bos_mu
FROM odeme o LEFT JOIN etiket e ON false
WHERE o.odeme_no = 1;

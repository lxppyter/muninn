-- 8.4 Binary Data Types
-- Hızlı Kargo: the courier's signature is stored as raw bytes. bytea keeps
-- any byte, including zero, which text cannot.

-- @example kurulum
CREATE TABLE teslim_imza (
    gonderi_no  integer PRIMARY KEY,
    imza        bytea NOT NULL
);
INSERT INTO teslim_imza VALUES (101, '\x89504e470d0a1a0a');

-- @example hex
SELECT imza, length(imza) AS bayt, pg_column_size(imza) AS saklanan
FROM teslim_imza;

-- @example metin-bayt
SELECT 'ş'::bytea AS s_harfi, length('ş'::bytea) AS bayt;

-- @example base64
SELECT encode(imza, 'base64') AS base64,
       decode(encode(imza, 'base64'), 'base64') = imza AS geri_ayni
FROM teslim_imza;

-- @example sifir-bayt error
SELECT convert_from('\x4b61006772'::bytea, 'UTF8');

-- 6.2 Updating Data
-- Cüzdan: account balances change all day. Every change is an UPDATE.

-- @example kurulum
CREATE TABLE hesap (
    hesap_no       integer PRIMARY KEY,
    sahip          text NOT NULL,
    bakiye         numeric(12,2) NOT NULL CHECK (bakiye >= 0),
    onceki_bakiye  numeric(12,2),
    durum          text NOT NULL DEFAULT 'aktif',
    kampanya       text
);
INSERT INTO hesap (hesap_no, sahip, bakiye, durum, kampanya) VALUES
    (1, 'Aslı', 1200.00, 'aktif', 'yaz'),
    (2, 'Barış', 80.00, 'aktif', NULL),
    (3, 'Ceren', 5400.00, 'aktif', NULL),
    (4, 'Doruk', 0.00, 'kapalı', NULL);
SELECT hesap_no, sahip, bakiye, durum, kampanya FROM hesap ORDER BY hesap_no;

-- @example tek
UPDATE hesap SET bakiye = 1500.00 WHERE hesap_no = 1;
SELECT hesap_no, bakiye FROM hesap WHERE hesap_no = 1;

-- @example ifade
UPDATE hesap SET bakiye = bakiye * 1.05 WHERE durum = 'aktif';
SELECT hesap_no, sahip, bakiye FROM hesap ORDER BY hesap_no;

-- @example coklu-kolon
UPDATE hesap SET durum = 'dondurulmuş', kampanya = 'yok' WHERE hesap_no = 2;
SELECT hesap_no, durum, kampanya FROM hesap WHERE hesap_no = 2;

-- @example eski-deger
UPDATE hesap SET bakiye = bakiye - 100, onceki_bakiye = bakiye
WHERE hesap_no = 3;
SELECT hesap_no, onceki_bakiye, bakiye FROM hesap WHERE hesap_no = 3;

-- @example default
UPDATE hesap SET durum = DEFAULT WHERE hesap_no = 2;
SELECT hesap_no, durum FROM hesap WHERE hesap_no = 2;

-- @example sifir
UPDATE hesap SET bakiye = 0 WHERE hesap_no = 99;

-- @example null-esit
UPDATE hesap SET kampanya = 'kış' WHERE kampanya = NULL;
UPDATE hesap SET kampanya = 'kış' WHERE kampanya IS NULL;
SELECT hesap_no, kampanya FROM hesap ORDER BY hesap_no;

-- @example check-hata error
UPDATE hesap SET bakiye = bakiye - 1000;

-- @example check-hata-sonra
SELECT hesap_no, bakiye FROM hesap ORDER BY hesap_no;

-- @example wheresiz
CREATE TABLE hesap_deneme AS SELECT hesap_no, sahip, bakiye FROM hesap;
UPDATE hesap_deneme SET bakiye = 0;
SELECT * FROM hesap_deneme ORDER BY hesap_no;

-- @example anahtarsiz
CREATE TABLE havale_log (gonderen text, tutar numeric);
INSERT INTO havale_log VALUES ('Aslı', 50), ('Aslı', 50), ('Barış', 20);
UPDATE havale_log SET tutar = 60 WHERE gonderen = 'Aslı' AND tutar = 50;
SELECT * FROM havale_log;

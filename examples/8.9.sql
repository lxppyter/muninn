-- 8.9 Network Address Types
-- Cüzdan: the login log keeps the IP address of every sign-in. Security
-- asks which logins came from the office network.

-- @example kurulum
CREATE TABLE giris_log (
    giris_no   integer PRIMARY KEY,
    kullanici  text NOT NULL,
    ip         inet NOT NULL
);
INSERT INTO giris_log VALUES
    (1, 'ayse',  '10.20.5.14'),
    (2, 'mehmet', '10.20.7.3'),
    (3, 'ayse',  '85.105.33.9'),
    (4, 'zeynep', '2001:db8::42');

-- @example alt-ag
SELECT giris_no, kullanici, ip
FROM giris_log
WHERE ip << '10.20.0.0/16'
ORDER BY giris_no;

-- @example gecersiz error
INSERT INTO giris_log VALUES (5, 'ali', '10.20.300.1');

-- @example cidr-hata error
SELECT '10.20.5.14/16'::cidr;

-- @example dba
SELECT pg_typeof(client_addr) AS tip
FROM pg_stat_activity
WHERE pid = pg_backend_pid();

-- @example boyut
SELECT ip, family(ip) AS surum, pg_column_size(ip) AS bayt
FROM giris_log WHERE giris_no IN (1, 4) ORDER BY giris_no;

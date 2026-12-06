-- 7.2 Table Expressions
-- Martı Otel: rooms, guests and reservations. Every report starts with a
-- table expression: FROM (joins, subqueries, functions), WHERE, GROUP BY.

-- @example kurulum
CREATE TABLE oda (
    oda_no  integer PRIMARY KEY,
    kat     integer NOT NULL,
    tip     text NOT NULL
);
CREATE TABLE misafir (
    misafir_id  integer PRIMARY KEY,
    ad          text NOT NULL,
    sehir       text NOT NULL
);
CREATE TABLE rezervasyon (
    rez_no      integer PRIMARY KEY,
    misafir_id  integer NOT NULL REFERENCES misafir,
    oda_no      integer REFERENCES oda,
    giris       date NOT NULL,
    gece        integer NOT NULL,
    tutar       numeric(8,2) NOT NULL
);
INSERT INTO oda VALUES (101, 1, 'tek'), (102, 1, 'çift'), (201, 2, 'çift'), (202, 2, 'süit'), (301, 3, 'süit');
INSERT INTO misafir VALUES (1, 'Ayla', 'İzmir'), (2, 'Bora', 'Ankara'), (3, 'Cem', 'İzmir'), (4, 'Deniz', 'Bursa');
INSERT INTO rezervasyon VALUES
    (1, 1, 101, '2026-12-01', 2, 3000), (2, 1, 202, '2026-12-10', 1, 4000),
    (3, 2, 102, '2026-12-03', 3, 5400), (4, 3, 201, '2026-12-05', 2, 3600),
    (5, 2, NULL, '2026-12-20', 1, 1800);

-- ===== Joins =====

-- @example virgul
SELECT count(*) AS satir FROM oda, misafir;

-- @example cross
SELECT m.ad, h.hizmet
FROM misafir m CROSS JOIN (VALUES ('kahvaltı'), ('spa')) AS h(hizmet)
WHERE m.sehir = 'İzmir'
ORDER BY m.ad, h.hizmet;

-- @example inner
SELECT r.rez_no, m.ad, r.oda_no
FROM rezervasyon r JOIN misafir m ON r.misafir_id = m.misafir_id
ORDER BY r.rez_no;

-- @example using
SELECT *
FROM misafir JOIN rezervasyon USING (misafir_id)
WHERE rez_no = 1;

-- @example natural
SELECT count(*) AS satir FROM misafir NATURAL JOIN rezervasyon;

-- @example natural-tuzak
ALTER TABLE misafir ADD COLUMN notu text;
ALTER TABLE rezervasyon ADD COLUMN notu text;
SELECT count(*) AS satir FROM misafir NATURAL JOIN rezervasyon;
ALTER TABLE misafir DROP COLUMN notu;
ALTER TABLE rezervasyon DROP COLUMN notu;

-- @example left
SELECT m.ad, r.rez_no, r.giris
FROM misafir m LEFT JOIN rezervasyon r ON r.misafir_id = m.misafir_id
ORDER BY m.ad, r.rez_no;

-- @example full
SELECT o.oda_no, r.rez_no
FROM oda o FULL JOIN rezervasyon r ON r.oda_no = o.oda_no
ORDER BY o.oda_no, r.rez_no;

-- @example on-filtre
SELECT m.ad, r.rez_no
FROM misafir m LEFT JOIN rezervasyon r
    ON r.misafir_id = m.misafir_id AND r.giris >= '2026-12-05'
ORDER BY m.ad, r.rez_no;

-- @example where-filtre
SELECT m.ad, r.rez_no
FROM misafir m LEFT JOIN rezervasyon r
    ON r.misafir_id = m.misafir_id
WHERE r.giris >= '2026-12-05'
ORDER BY m.ad, r.rez_no;

-- @example anti
SELECT m.ad
FROM misafir m LEFT JOIN rezervasyon r ON r.misafir_id = m.misafir_id
WHERE r.rez_no IS NULL;

-- @example kendine
SELECT a.ad AS misafir_1, b.ad AS misafir_2, a.sehir
FROM misafir a JOIN misafir b
    ON a.sehir = b.sehir AND a.misafir_id < b.misafir_id;

-- ===== Aliases =====

-- @example takma-ad-hata error
SELECT * FROM misafir AS m WHERE misafir.ad = 'Ayla';

-- @example kolon-takma
SELECT * FROM oda AS o(no, k) WHERE k = 2;

-- ===== Subqueries and table functions =====

-- @example alt-sorgu
SELECT m.ad, t.toplam
FROM (SELECT misafir_id, sum(tutar) AS toplam FROM rezervasyon GROUP BY misafir_id) AS t
JOIN misafir m USING (misafir_id)
ORDER BY t.toplam DESC;

-- @example values-tablo
SELECT o.oda_no, o.tip, i.oran
FROM oda o JOIN (VALUES ('tek', 0.10), ('süit', 0.15)) AS i(tip, oran) USING (tip)
ORDER BY o.oda_no;

-- @example fonksiyon
SELECT gun::date, count(r.rez_no) AS dolu_oda
FROM generate_series('2026-12-01'::date, '2026-12-05', '1 day') AS gun
LEFT JOIN rezervasyon r ON gun >= r.giris AND gun < r.giris + r.gece
GROUP BY gun ORDER BY gun;

-- @example ordinality
SELECT *
FROM unnest(ARRAY['wifi', 'kahvaltı', 'otopark']) WITH ORDINALITY AS h(hizmet, sira);

-- @example rows-from
SELECT *
FROM ROWS FROM (generate_series(101, 103), unnest(ARRAY['temiz', 'kirli'])) AS t(oda, durum);

-- @example lateral
SELECT m.ad, son.giris, son.tutar
FROM misafir m
LEFT JOIN LATERAL (
    SELECT r.giris, r.tutar FROM rezervasyon r
    WHERE r.misafir_id = m.misafir_id
    ORDER BY r.giris DESC LIMIT 1
) AS son ON true
ORDER BY m.ad;

-- @example lateral-hata error
SELECT m.ad, son.giris
FROM misafir m
LEFT JOIN (
    SELECT r.giris FROM rezervasyon r
    WHERE r.misafir_id = m.misafir_id
    ORDER BY r.giris DESC LIMIT 1
) AS son ON true;

-- ===== GROUP BY and HAVING =====

-- @example group
SELECT m.misafir_id, m.ad, count(*) AS rez, sum(r.tutar) AS toplam
FROM misafir m JOIN rezervasyon r USING (misafir_id)
GROUP BY m.misafir_id
ORDER BY m.misafir_id;

-- @example group-hata error
SELECT r.misafir_id, r.giris, sum(r.tutar)
FROM rezervasyon r
GROUP BY r.misafir_id;

-- @example having
SELECT misafir_id, sum(tutar) AS toplam
FROM rezervasyon
GROUP BY misafir_id
HAVING sum(tutar) > 5000
ORDER BY misafir_id;

-- @example tek-grup
SELECT count(*) AS rez, sum(tutar) AS toplam
FROM rezervasyon
WHERE giris >= '2027-01-01';

-- @example group-agg-hata error
SELECT sum(tutar) FROM rezervasyon GROUP BY sum(tutar);

-- ===== GROUPING SETS, CUBE, ROLLUP =====

-- @example rollup
SELECT o.kat, o.tip, sum(r.tutar) AS ciro
FROM rezervasyon r JOIN oda o USING (oda_no)
GROUP BY ROLLUP (o.kat, o.tip)
ORDER BY o.kat NULLS LAST, o.tip NULLS LAST;

-- @example grouping-sets
SELECT o.kat, o.tip, sum(r.tutar) AS ciro, GROUPING(o.kat, o.tip) AS g
FROM rezervasyon r JOIN oda o USING (oda_no)
GROUP BY GROUPING SETS ((o.kat), (o.tip), ())
ORDER BY g, o.kat, o.tip;

-- @example cube
SELECT count(*) AS satir
FROM (SELECT 1 FROM rezervasyon r JOIN oda o USING (oda_no)
      GROUP BY CUBE (o.kat, o.tip)) AS c;

-- @example group-distinct
SELECT
    (SELECT count(*) FROM (SELECT 1 FROM oda GROUP BY ROLLUP (kat, tip), ROLLUP (kat, oda_no)) x) AS tekrarli,
    (SELECT count(*) FROM (SELECT 1 FROM oda GROUP BY DISTINCT ROLLUP (kat, tip), ROLLUP (kat, oda_no)) x) AS distinct_ile;

-- ===== Window functions after grouping =====

-- @example pencere
SELECT misafir_id, sum(tutar) AS toplam,
       rank() OVER (ORDER BY sum(tutar) DESC) AS sira
FROM rezervasyon
GROUP BY misafir_id
ORDER BY sira;

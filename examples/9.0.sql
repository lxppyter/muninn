-- 9.0 Overview: Which Functions?
-- How many functions and operators does PostgreSQL 19 ship with, and how do
-- you find one you do not remember?

-- @example sayilar
SELECT (SELECT count(*) FROM pg_proc)     AS fonksiyon_sayisi,
       (SELECT count(*) FROM pg_operator) AS operator_sayisi;

-- @example operator-fonksiyon
SELECT 2 + 3 AS operatorle,
       int4pl(2, 3) AS fonksiyonla,
       (SELECT oprcode FROM pg_operator
        WHERE oprname = '+' AND oprleft = 'int4'::regtype
          AND oprright = 'int4'::regtype) AS arkasindaki_fonksiyon;

-- @example arama
SELECT DISTINCT p.proname AS fonksiyon, d.description AS aciklama
FROM pg_proc AS p
JOIN pg_description AS d
  ON d.objoid = p.oid AND d.classoid = 'pg_proc'::regclass
WHERE d.description ILIKE '%truncate%'
ORDER BY p.proname;

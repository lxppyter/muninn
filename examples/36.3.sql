-- 36.3 User-Defined Functions
-- Cüzdan: the same small job written as an SQL function and as a PL/pgSQL
-- function; both are called the same way. pg_proc shows the four kinds.

-- @example kurulum
CREATE TABLE hesaplar (id int PRIMARY KEY, sahip text NOT NULL, bakiye numeric(12,2) NOT NULL);
INSERT INTO hesaplar VALUES (1, 'Ayşe', 1250.00), (2, 'Mehmet', 80.50), (3, 'Zeynep', 0.00);

-- @example iki-dil
CREATE FUNCTION bakiye_sql(p_id int) RETURNS numeric
LANGUAGE sql
AS $$ SELECT bakiye FROM hesaplar WHERE id = p_id $$;

CREATE FUNCTION bakiye_plpgsql(p_id int) RETURNS numeric
LANGUAGE plpgsql
AS $$
BEGIN
  RETURN (SELECT bakiye FROM hesaplar WHERE id = p_id);
END
$$;

SELECT bakiye_sql(1) AS sql_ile, bakiye_plpgsql(1) AS plpgsql_ile;

-- @example kume
CREATE FUNCTION bos_hesaplar() RETURNS SETOF hesaplar
LANGUAGE sql
AS $$ SELECT * FROM hesaplar WHERE bakiye = 0 $$;

SELECT * FROM bos_hesaplar();

-- @example dort-tur
SELECT l.lanname AS dil, count(*) AS fonksiyon
FROM pg_proc p JOIN pg_language l ON l.oid = p.prolang
GROUP BY l.lanname
ORDER BY count(*) DESC;

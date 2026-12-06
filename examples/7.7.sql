-- 7.7 VALUES Lists
-- Cüzdan: exchange rates and corrections arrive as a short list in the
-- query itself, not as a table. VALUES turns that list into a table.

-- @example kurulum
CREATE TABLE hesap (
    hesap_id     integer PRIMARY KEY,
    sahip        text NOT NULL,
    para_birimi  text NOT NULL,
    bakiye       numeric(12,2) NOT NULL
);
INSERT INTO hesap VALUES
    (1, 'Aslı',  'TRY', 1500.00),
    (2, 'Barış', 'USD',  200.00),
    (3, 'Ceren', 'EUR',  120.00),
    (4, 'Deniz', 'USD',   50.00);

-- ===== A table from constants =====

-- @example values
VALUES ('USD', 42.50), ('EUR', 49.20), ('TRY', 1.00);

-- @example takma-ad
SELECT * FROM (VALUES ('USD', 42.50), ('EUR', 49.20), ('TRY', 1.00)) AS kur (para_birimi, oran);

-- @example union-esdeger
SELECT 'USD' AS para_birimi, 42.50 AS oran
UNION ALL SELECT 'EUR', 49.20
UNION ALL SELECT 'TRY', 1.00;

-- @example siralama
VALUES ('USD', 42.50), ('EUR', 49.20), ('TRY', 1.00)
ORDER BY 2 DESC
LIMIT 2;

-- ===== Joining with a table =====

-- @example join
SELECT h.sahip, h.bakiye, h.para_birimi, h.bakiye * kur.oran AS tl_karsiligi
FROM hesap h
JOIN (VALUES ('USD', 42.50), ('EUR', 49.20), ('TRY', 1.00)) AS kur (para_birimi, oran)
    USING (para_birimi)
ORDER BY tl_karsiligi DESC;

-- ===== Types and rules =====

-- @example tip-numeric
SELECT column1, pg_typeof(column1) FROM (VALUES (1), (2.5)) AS v;

-- @example tip-text
SELECT column1, pg_typeof(column1) FROM (VALUES ('2026-12-01'), ('2026-12-05')) AS v;

-- @example tip-cast
SELECT column1, pg_typeof(column1) FROM (VALUES ('2026-12-01'::date), ('2026-12-05')) AS v;

-- @example tip-hata error
VALUES ('USD'), (42);

-- @example uzunluk-hata error
VALUES ('USD', 42.50), ('EUR');

-- @example default-hata error
SELECT * FROM (VALUES (1, DEFAULT)) AS v;

-- ===== Bulk update =====

-- @example toplu-update
UPDATE hesap
SET bakiye = hesap.bakiye + d.tutar
FROM (VALUES (1, 250.00), (3, -20.00), (4, 15.00)) AS d (hesap_id, tutar)
WHERE hesap.hesap_id = d.hesap_id
RETURNING hesap.hesap_id, hesap.sahip, old.bakiye AS eski, new.bakiye AS yeni;

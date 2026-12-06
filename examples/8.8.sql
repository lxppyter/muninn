-- 8.8 Geometric Types
-- Patili Veteriner: two clinics on a map. The built-in geometric types work
-- on a flat plane, not on the Earth.

-- @example duzlem
SELECT point '(3,4)' <-> point '(0,0)'           AS uzaklik,
       point '(1,1)' <@ box '((0,0),(2,2))'     AS kutunun_icinde,
       circle '((0,0),5)' @> point '(3,4)'      AS cemberin_icinde;

-- @example harita
SELECT point '(29.03,40.99)' <-> point '(29.00,41.04)' AS kadikoy_besiktas;

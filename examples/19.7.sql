-- 19.7 Query Planning
-- Patili Veteriner: 500,000 visits. Planner cost settings (random_page_cost
-- on SSD) and plan_cache_mode with skewed data.

-- @example ayarlar
SELECT name, setting, unit
FROM pg_settings
WHERE name IN ('seq_page_cost', 'random_page_cost', 'cpu_tuple_cost', 'cpu_index_tuple_cost',
               'cpu_operator_cost', 'effective_cache_size', 'default_statistics_target',
               'plan_cache_mode', 'jit', 'join_collapse_limit')
ORDER BY name;

-- @example kurulum
CREATE TABLE ziyaretler (
  id        int PRIMARY KEY,
  hasta_id  int NOT NULL,
  tur       text NOT NULL,
  ucret     numeric(8,2) NOT NULL
);
INSERT INTO ziyaretler
SELECT g, 1 + (g::bigint * 7919) % 100000,
       CASE WHEN g % 100 = 0 THEN 'kuş' ELSE 'kedi' END,
       200 + g % 1800
FROM generate_series(1, 500000) AS g;
CREATE INDEX ON ziyaretler (hasta_id);
CREATE INDEX ON ziyaretler (tur);
SET default_statistics_target = 1000;
ANALYZE ziyaretler;
SELECT tur, count(*) FROM ziyaretler GROUP BY tur ORDER BY tur;

-- @example rpc-varsayilan
SET LOCAL max_parallel_workers_per_gather = 0;
EXPLAIN (COSTS OFF)
SELECT sum(ucret) FROM ziyaretler WHERE hasta_id BETWEEN 1 AND 15000;

-- @example rpc-ssd
SET LOCAL max_parallel_workers_per_gather = 0;
SET LOCAL random_page_cost = 1.1;
EXPLAIN (COSTS OFF)
SELECT sum(ucret) FROM ziyaretler WHERE hasta_id BETWEEN 1 AND 15000;

-- @example prepare
SET LOCAL max_parallel_workers_per_gather = 0;
PREPARE tur_say(text) AS SELECT count(*) FROM ziyaretler WHERE tur = $1;
EXPLAIN (COSTS OFF) EXECUTE tur_say('kuş');
EXPLAIN (COSTS OFF) EXECUTE tur_say('kedi');

-- @example generic
SET LOCAL max_parallel_workers_per_gather = 0;
SET LOCAL plan_cache_mode = force_generic_plan;
EXPLAIN (COSTS OFF) EXECUTE tur_say('kedi');

-- 11.5 Combining Multiple Indexes
-- Patili Veteriner: 200 000 appointments, 20 vets, 30 treatment types.
-- Separate indexes on vet and treatment; queries ask for both, or either.

-- @example kurulum
SET max_parallel_workers_per_gather = 0;
CREATE TABLE randevular (
  id            int PRIMARY KEY,
  veteriner_id  int NOT NULL,
  islem_id      int NOT NULL,
  hasta_id      int NOT NULL
);
INSERT INTO randevular
SELECT g, g % 20 + 1, (g / 20) % 30 + 1, (g::bigint * 7919) % 40000 + 1
FROM generate_series(1, 200000) AS g;
CREATE INDEX randevular_veteriner ON randevular (veteriner_id);
CREATE INDEX randevular_islem ON randevular (islem_id);
ANALYZE randevular;
SELECT count(*) FROM randevular WHERE veteriner_id = 3;

-- @example and
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT count(*) FROM randevular WHERE veteriner_id = 3 AND islem_id = 7;

-- @example or
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT count(*) FROM randevular WHERE islem_id = 7 OR islem_id = 12 OR veteriner_id = 3;

-- @example or-eksik
EXPLAIN (COSTS OFF)
SELECT count(*) FROM randevular WHERE islem_id = 7 OR hasta_id = 1234;

-- @example bilesik
CREATE INDEX randevular_vet_islem ON randevular (veteriner_id, islem_id);
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
SELECT count(*) FROM randevular WHERE veteriner_id = 3 AND islem_id = 7;

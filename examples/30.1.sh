# 30.1 What Is JIT compilation: JIT is off by default in PostgreSQL 19,
# pg_jit_available() before and after SET jit = on, a CPU-bound report
# query on a million sales rows with JIT, the accelerated operations
# (expressions, tuple deforming) switched off one by one, inlining and
# optimization switched on, and the JIT timing line with times masked.
# Parallel query is off so the plan has a single process.

# @example kur
initdb -D /srv/market/veri > /dev/null 2>&1
echo "max_parallel_workers_per_gather = 0" >> /srv/market/veri/postgresql.conf
pg_ctl -D /srv/market/veri -l /srv/market/veri.log start > /dev/null
psql -q -c "CREATE DATABASE market"
psql -d market -q -c "CREATE TABLE satislar (id int, urun_id int, adet int, fiyat numeric)" -c "INSERT INTO satislar SELECT g, g % 500, g % 7 + 1, (g % 1000) / 10.0 FROM generate_series(1, 1000000) g" -c "VACUUM ANALYZE satislar"
psql -d market -c "SHOW jit" -c "SELECT pg_jit_available()"
psql -d market -c "SET jit = on" -c "SELECT pg_jit_available()"

# @example jit
psql -d market -c "SET jit = on" -c "SET jit_above_cost = 10000" -c "EXPLAIN (ANALYZE, TIMING OFF, BUFFERS OFF, SUMMARY OFF) SELECT urun_id, sum(adet * fiyat) FROM satislar WHERE adet > 3 GROUP BY urun_id" | sed -E 's/cost=[0-9.]+\.\.[0-9.]+ rows=[0-9]+/cost=… rows=…/'

# @example islemler
for ayar in "jit_expressions = off" "jit_tuple_deforming = off"; do
  echo "== $ayar"
  JIT=$(psql -d market -Atc "SET jit = on" -c "SET jit_above_cost = 10000" -c "SET $ayar" -c "EXPLAIN (ANALYZE, TIMING OFF, BUFFERS OFF) SELECT urun_id, sum(adet * fiyat) FROM satislar WHERE adet > 3 GROUP BY urun_id" | sed -n '/JIT:/,/Options/p')
  echo "${JIT:-(planda JIT bölümü yok)}"
done

# @example inlining
psql -d market -Atc "SET jit = on" -c "SET jit_above_cost = 10000" -c "SET jit_inline_above_cost = 10000" -c "SET jit_optimize_above_cost = 10000" -c "EXPLAIN (ANALYZE, BUFFERS OFF) SELECT urun_id, sum(adet * fiyat) FROM satislar WHERE adet > 3 GROUP BY urun_id" | sed -n '/JIT:/,/Timing/p' | sed -E 's/[0-9]+\.[0-9]+ ms/… ms/g'

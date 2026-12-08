# 30.4 JIT Extensibility: where the LLVM bitcode used for inlining lives
# ($pkglibdir/bitcode), the bitcode of PostgreSQL's own functions
# (postgres/ and postgres.index.bc), an extension's bitcode (pg_trgm),
# a JIT query with inlining that uses the extension's operator, and the
# provider library llvmjit.so named by jit_provider.

# @example dizin
LIB=$(pg_config --pkglibdir)
echo "pkglibdir: $LIB"
ls "$LIB/bitcode" | grep -E '^(postgres|pg_trgm|cube|hstore)(\.index\.bc)?$'
echo "postgres altında $(find "$LIB/bitcode/postgres" -name '*.bc' | wc -l | awk '{print ($1 > 100) ? "100+" : $1}') .bc dosyası"
find "$LIB/bitcode/pg_trgm" -name '*.bc' | sed "s|$LIB/||" | sort

# @example eklenti
initdb -D /srv/patili/veri > /dev/null 2>&1
echo "max_parallel_workers_per_gather = 0" >> /srv/patili/veri/postgresql.conf
pg_ctl -D /srv/patili/veri -l /srv/patili/veri.log start > /dev/null
psql -q -c "CREATE DATABASE patili"
psql -d patili -q -c "CREATE EXTENSION pg_trgm" -c "CREATE TABLE hayvanlar (ad text)" -c "INSERT INTO hayvanlar SELECT 'Pamuk ' || g FROM generate_series(1, 200000) g" -c "VACUUM ANALYZE hayvanlar"
psql -d patili -Atc "SET jit = on" -c "SET jit_above_cost = 0" -c "SET jit_inline_above_cost = 0" -c "EXPLAIN (ANALYZE, TIMING OFF, BUFFERS OFF) SELECT count(*) FROM hayvanlar WHERE ad % 'Pamuk 12'" | sed -n '/JIT:/,/Options/p'

# @example saglayici
psql -d patili -Atc "SHOW jit_provider"
ls "$(pg_config --pkglibdir)" | grep '^llvmjit'

# 18.6 Upgrading a PostgreSQL Cluster: a real PostgreSQL 18 cluster upgraded
# to 19 with pg_upgrade, in the shell container (it has both versions).

# @example kur18
/usr/lib/postgresql/18/bin/initdb -D /srv/otel/18 --auth-local=peer --auth-host=scram-sha-256 > /dev/null
echo "log_line_prefix = ''" >> /srv/otel/18/postgresql.conf
/usr/lib/postgresql/18/bin/pg_ctl -D /srv/otel/18 -l /srv/otel/18.log start > /dev/null
psql -q <<'SQL'
CREATE TABLE rezervasyonlar (id int PRIMARY KEY, oda_no int, sehir text);
INSERT INTO rezervasyonlar SELECT g, 100 + g % 400, (ARRAY['İzmir','Antalya','Bodrum'])[1 + g % 400 % 3] FROM generate_series(1, 100000) AS g;
CREATE STATISTICS rez_oda_sehir (dependencies) ON oda_no, sehir FROM rezervasyonlar;
ANALYZE rezervasyonlar;
SQL

# @example surum18
psql -Atc "SELECT version()"
psql -Atc "SHOW server_version_num"
psql -c "SELECT statistics_name, dependencies IS NOT NULL AS dolu FROM pg_stats_ext WHERE tablename = 'rezervasyonlar'"

# @example kur19-checksumsuz
/usr/lib/postgresql/18/bin/pg_ctl -D /srv/otel/18 stop > /dev/null
initdb -D /srv/otel/19 --no-data-checksums --auth-local=peer --auth-host=scram-sha-256 > /dev/null
echo ok

# @example check-hata error
cd /srv/otel
pg_upgrade -b /usr/lib/postgresql/18/bin -B /usr/lib/postgresql/19/bin \
  -d /srv/otel/18 -D /srv/otel/19 --check

# @example kur19
rm -rf /srv/otel/19
initdb -D /srv/otel/19 --auth-local=peer --auth-host=scram-sha-256 > /dev/null
echo ok

# @example check
cd /srv/otel
pg_upgrade -b /usr/lib/postgresql/18/bin -B /usr/lib/postgresql/19/bin \
  -d /srv/otel/18 -D /srv/otel/19 --check

# @example upgrade
cd /srv/otel
pg_upgrade -b /usr/lib/postgresql/18/bin -B /usr/lib/postgresql/19/bin \
  -d /srv/otel/18 -D /srv/otel/19

# @example sonra
echo "log_line_prefix = ''" >> /srv/otel/19/postgresql.conf
pg_ctl -D /srv/otel/19 -l /srv/otel/19.log start > /dev/null
psql -Atc "SELECT version()"
psql -Atc "SELECT count(*) FROM rezervasyonlar"

# @example istatistik
psql -c "SELECT attname, n_distinct FROM pg_stats WHERE tablename = 'rezervasyonlar' ORDER BY attname"
psql -c "SELECT statistics_name, dependencies IS NOT NULL AS dolu FROM pg_stats_ext WHERE tablename = 'rezervasyonlar'"

# @example eksik-istatistik
vacuumdb --all --analyze-in-stages --missing-stats-only

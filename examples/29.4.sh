# 29.4 Row Filters: a publication WHERE (sube = 'İzmir'), the initial copy
# respecting the filter, a mutable function refused in the filter, UPDATE
# refused because the filter column is not in the replica identity, a unique
# index used as replica identity, and UPDATEs that move rows into or out of
# the filter turning into INSERT or DELETE on the subscriber.

# @example kur
initdb -D /srv/otel/merkez > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/otel/merkez/postgresql.conf
pg_ctl -D /srv/otel/merkez -l /srv/otel/merkez.log start > /dev/null
psql -q -c "CREATE DATABASE otel"
psql -d otel -q <<'SQL'
CREATE TABLE rezervasyonlar (id int PRIMARY KEY, sube text NOT NULL, misafir text, giris date);
INSERT INTO rezervasyonlar VALUES
  (1, 'İzmir', 'Elif Kaya', '2026-12-20'),
  (2, 'Bodrum', 'Can Demir', '2026-12-21'),
  (3, 'İzmir', 'Deniz Ak', '2026-12-22'),
  (4, 'Bodrum', 'Ozan Er', '2026-12-23');
SQL
psql -d otel -c "CREATE PUBLICATION izmir_yayini FOR TABLE rezervasyonlar WHERE (sube = 'İzmir')"
psql -d otel -c "\dRp+ izmir_yayini" | sed -n '/^Tables/,$p'
initdb -D /srv/otel/izmir > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/otel/izmir/postgresql.conf
pg_ctl -D /srv/otel/izmir -o "-p 5433" -l /srv/otel/izmir.log start -w > /dev/null
psql -p 5433 -q -c "CREATE DATABASE sube"
pg_dump -d otel --schema-only -t rezervasyonlar | psql -p 5433 -d sube -q > /dev/null
psql -p 5433 -d sube -c "CREATE SUBSCRIPTION izmir_abone CONNECTION 'port=5432 dbname=otel' PUBLICATION izmir_yayini"
until [ "$(psql -p 5433 -d sube -Atc "SELECT bool_and(srsubstate = 'r') FROM pg_subscription_rel")" = "t" ]; do sleep 0.2; done
psql -p 5433 -d sube -c "SELECT * FROM rezervasyonlar ORDER BY id"

# @example ifade error
psql -d otel -c "CREATE PUBLICATION gelecek FOR TABLE rezervasyonlar WHERE (giris > now())"

# @example kimlik error
psql -d otel -c "UPDATE rezervasyonlar SET misafir = 'Elif Kaya Demir' WHERE id = 1"

# @example indeks
psql -d otel <<'SQL'
CREATE UNIQUE INDEX rez_id_sube ON rezervasyonlar (id, sube);
ALTER TABLE rezervasyonlar REPLICA IDENTITY USING INDEX rez_id_sube;
UPDATE rezervasyonlar SET misafir = 'Elif Kaya Demir' WHERE id = 1;
SQL
until [ "$(psql -p 5433 -d sube -Atc "SELECT misafir FROM rezervasyonlar WHERE id = 1")" = "Elif Kaya Demir" ]; do sleep 0.2; done
psql -p 5433 -d sube -c "SELECT * FROM rezervasyonlar ORDER BY id"

# @example tasima
psql -d otel -c "UPDATE rezervasyonlar SET sube = 'İzmir' WHERE id = 2" -c "UPDATE rezervasyonlar SET sube = 'Bodrum' WHERE id = 3" -c "UPDATE rezervasyonlar SET misafir = 'Ozan Eren' WHERE id = 4"
LSN=$(psql -Atc "SELECT pg_current_wal_lsn()")
until [ "$(psql -Atc "SELECT confirmed_flush_lsn >= '$LSN' FROM pg_replication_slots WHERE slot_name = 'izmir_abone'")" = "t" ]; do sleep 0.2; done
psql -d otel -Atc "SELECT 'merkez: ' || string_agg(id || ' ' || sube, ', ' ORDER BY id) FROM rezervasyonlar"
psql -p 5433 -d sube -c "SELECT * FROM rezervasyonlar ORDER BY id"

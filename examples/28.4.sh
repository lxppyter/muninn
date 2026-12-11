# 28.4 Asynchronous Commit: what is lost, and what is never lost.
# Oyun: a game studio stores score events with synchronous_commit off.

# @example kur
#? wal_writer_delay'i 10 saniyeye çıkarıyoruz: risk penceresi büyüsün, görebilelim.
initdb -D /srv/oyun > /dev/null 2>&1
cat >> /srv/oyun/postgresql.conf <<'CONF'
log_line_prefix = ''
wal_writer_delay = 10s
autovacuum = off
CONF
pg_ctl -D /srv/oyun -l /srv/oyun.log -w start > /dev/null
psql -qc "CREATE TABLE skor (oyuncu text, puan int)" -c "CREATE TABLE gecici (id int)" -c "CHECKPOINT"
psql -Atc "SELECT 'wal_writer_delay = ' || current_setting('wal_writer_delay')"

# @example kayip
#? Asenkron COMMIT başarı döndü; WAL diske yazılmadan sunucu immediate kapandı.
psql -c "SET synchronous_commit = off" -c "INSERT INTO skor VALUES ('kartal', 900)"
pg_ctl -D /srv/oyun -m immediate -w stop > /dev/null
pg_ctl -D /srv/oyun -l /srv/oyun.log -w start > /dev/null
psql -Atc "SELECT 'kurtarmadan sonra skor: ' || count(*) || ' satır' FROM skor"

# @example senkron
#? Aynı durum, varsayılan synchronous_commit = on: COMMIT WAL diske yazılınca döner.
psql -c "INSERT INTO skor VALUES ('kartal', 900)"
pg_ctl -D /srv/oyun -m immediate -w stop > /dev/null
pg_ctl -D /srv/oyun -l /srv/oyun.log -w start > /dev/null
psql -Atc "SELECT 'kurtarmadan sonra skor: ' || count(*) || ' satır' FROM skor"

# @example drop
#? DROP TABLE, synchronous_commit = off olsa bile senkron COMMIT edilir.
psql -c "SET synchronous_commit = off" -c "DROP TABLE gecici"
pg_ctl -D /srv/oyun -m immediate -w stop > /dev/null
pg_ctl -D /srv/oyun -l /srv/oyun.log -w start > /dev/null
psql -Atc "SELECT 'gecici tablosu: ' || coalesce(to_regclass('gecici')::text, 'yok')"

# @example islem
#? İşlem başına: SET LOCAL yalnızca o işlemin COMMIT'ini asenkron yapar.
psql -At <<'SQL'
BEGIN;
SET LOCAL synchronous_commit = off;
INSERT INTO skor VALUES ('serce', 120);
SELECT 'işlem içinde: ' || current_setting('synchronous_commit');
COMMIT;
SELECT 'işlemden sonra: ' || current_setting('synchronous_commit');
SQL

# 29.8 Conflicts: a row inserted locally on the subscriber makes the
# publisher's INSERT fail (insert_exists, apply worker retries forever),
# pg_stat_subscription_stats, fixing by deleting the local row, ALTER
# SUBSCRIPTION ... SKIP with the LSN from the log, disable_on_error, and
# conflicts that are only logged (update_missing, delete_missing).

# @example kur
initdb -D /srv/vet/merkez > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/vet/merkez/postgresql.conf
pg_ctl -D /srv/vet/merkez -l /srv/vet/merkez.log start > /dev/null
psql -q -c "CREATE DATABASE klinik"
psql -d klinik -q -c "CREATE TABLE randevular (id int PRIMARY KEY, hasta text, saat text)" -c "INSERT INTO randevular VALUES (1, 'Pamuk', '09:00'), (2, 'Karabaş', '09:30')" -c "CREATE PUBLICATION randevu_yayini FOR TABLE randevular"
initdb -D /srv/vet/sube > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/vet/sube/postgresql.conf
pg_ctl -D /srv/vet/sube -o "-p 5433" -l /srv/vet/sube.log start -w > /dev/null
psql -p 5433 -q -c "CREATE DATABASE klinik"
psql -p 5433 -d klinik -q -c "CREATE TABLE randevular (id int PRIMARY KEY, hasta text, saat text)"
psql -p 5433 -d klinik -q -c "CREATE SUBSCRIPTION randevu_abone CONNECTION 'port=5432 dbname=klinik' PUBLICATION randevu_yayini" 2> /dev/null
until [ "$(psql -p 5433 -d klinik -Atc "SELECT count(*) FROM randevular")" = "2" ]; do sleep 0.2; done
psql -p 5433 -d klinik -c "SELECT * FROM randevular ORDER BY id"

# @example cakisma error
psql -p 5433 -d klinik -c "INSERT INTO randevular VALUES (3, 'Boncuk', '10:00')"
psql -d klinik -c "INSERT INTO randevular VALUES (3, 'Zeytin', '10:00')" -c "INSERT INTO randevular VALUES (4, 'Duman', '10:30')"
until [ "$(grep -c 'conflict=insert_exists' /srv/vet/sube.log)" -ge 2 ]; do sleep 0.2; done
grep -m 1 -A 3 'conflict detected' /srv/vet/sube.log | sed -E 's|[0-9A-F]+/[0-9A-F]{8}|X/XXXXXXXX|g; s/transaction [0-9]+/transaction N/g; s/"pg_[0-9]+"/"pg_N"/'
psql -p 5433 -d klinik -Atc "SELECT 'abonedeki randevular: ' || string_agg(id || ' ' || hasta, ', ' ORDER BY id) FROM randevular"
exit 1

# @example istatistik
psql -p 5433 -d klinik -c "SELECT subname, apply_error_count > 0 AS hata_var, confl_insert_exists > 0 AS insert_exists FROM pg_stat_subscription_stats"

# @example coz
psql -p 5433 -d klinik -c "DELETE FROM randevular WHERE id = 3"
until [ "$(psql -p 5433 -d klinik -Atc "SELECT count(*) FROM randevular")" = "4" ]; do sleep 0.2; done
psql -p 5433 -d klinik -c "SELECT * FROM randevular ORDER BY id"

# @example atla
psql -p 5433 -d klinik -q -c "INSERT INTO randevular VALUES (5, 'Tarçın', '11:00')"
psql -d klinik -q <<'SQL'
BEGIN;
INSERT INTO randevular VALUES (5, 'Fındık', '11:00');
INSERT INTO randevular VALUES (6, 'Mia', '11:30');
COMMIT;
SQL
until grep -q 'remote row (5' /srv/vet/sube.log; do sleep 0.2; done
LSN=$(grep -o 'finished at [0-9A-F]*/[0-9A-F]*' /srv/vet/sube.log | tail -1 | cut -d' ' -f3)
psql -p 5433 -d klinik -c "ALTER SUBSCRIPTION randevu_abone SKIP (lsn = '$LSN')"
until grep -q 'completed skipping' /srv/vet/sube.log; do sleep 0.2; done
grep -m 1 'completed skipping' /srv/vet/sube.log | sed -E 's|[0-9A-F]+/[0-9A-F]{8}|X/XXXXXXXX|g'
psql -d klinik -q -c "INSERT INTO randevular VALUES (7, 'Limon', '12:00')"
until [ "$(psql -p 5433 -d klinik -Atc "SELECT count(*) FROM randevular WHERE id = 7")" = "1" ]; do sleep 0.2; done
psql -d klinik -Atc "SELECT 'merkez: ' || string_agg(id || ' ' || hasta, ', ' ORDER BY id) FROM randevular WHERE id >= 5"
psql -p 5433 -d klinik -Atc "SELECT 'şube:   ' || string_agg(id || ' ' || hasta, ', ' ORDER BY id) FROM randevular WHERE id >= 5"

# @example kapat
psql -p 5433 -d klinik -c "ALTER SUBSCRIPTION randevu_abone SET (disable_on_error = true)"
psql -p 5433 -d klinik -q -c "INSERT INTO randevular VALUES (8, 'Paşa', '13:00')"
psql -d klinik -q -c "INSERT INTO randevular VALUES (8, 'Kömür', '13:00')"
until [ "$(psql -p 5433 -d klinik -Atc "SELECT subenabled FROM pg_subscription")" = "f" ]; do sleep 0.2; done
grep -m 1 'has been disabled' /srv/vet/sube.log
psql -p 5433 -d klinik -c "SELECT subname, subenabled FROM pg_subscription"

# @example sadece-log
psql -p 5433 -d klinik -q -c "DELETE FROM randevular WHERE id = 8" -c "ALTER SUBSCRIPTION randevu_abone ENABLE"
until [ "$(psql -p 5433 -d klinik -Atc "SELECT hasta FROM randevular WHERE id = 8")" = "Kömür" ]; do sleep 0.2; done
psql -p 5433 -d klinik -q -c "DELETE FROM randevular WHERE id IN (1, 2)"
psql -d klinik -c "UPDATE randevular SET saat = '09:15' WHERE id = 1" -c "DELETE FROM randevular WHERE id = 2"
until grep -q 'conflict=delete_missing' /srv/vet/sube.log; do sleep 0.2; done
grep -E 'conflict=(update|delete)_missing' /srv/vet/sube.log
psql -p 5433 -d klinik -c "SELECT subenabled FROM pg_subscription"

# 23.1.2 Locale Behavior: the same customer names in two databases of one
# cluster, one en_US.UTF-8 and one C. Sort order, upper/lower/initcap,
# case-insensitive matching and regular expression character classes, and
# LIKE prefix searches that can use an ordinary index only in the C
# database; text_pattern_ops fixes that in the en_US database.

# @example kur
#? LANG=en_US.UTF-8 ile yeni bir veritabanı kümesi oluşturur; initdb locale'i bu ortam değişkeninden alır. Çıktısı ve hataları gizlenir.
LANG=en_US.UTF-8 initdb -D /srv/kargo/veri > /dev/null 2>&1
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/kargo/veri -l /srv/kargo/veri.log start > /dev/null
#? Biri en_US.UTF-8, biri C locale'li iki veritabanı oluşturur.
psql -q -c "CREATE DATABASE kargo_en LOCALE 'en_US.UTF-8' TEMPLATE template0" -c "CREATE DATABASE kargo_c LOCALE 'C' TEMPLATE template0"
# Aynı müşteri adları iki veritabanına da yazılır.
#? Her iki veritabanında musteriler tablosunu oluşturur ve aynı adları ekler.
for db in kargo_en kargo_c; do
  psql -d $db -q -c "CREATE TABLE musteriler (ad text)" -c "INSERT INTO musteriler VALUES ('Cem'), ('Çelik'), ('cansu'), ('Zeynep'), ('Şahin'), ('Selin'), ('Ömer'), ('Oya'), ('_test')"
done
#? pg_database'ten iki veritabanının locale'lerini gösterir.
psql -c "SELECT datname, datcollate, datctype FROM pg_database WHERE datname LIKE 'kargo%' ORDER BY 1"

# @example siralama
#? Adları her iki veritabanında sıralayıp tek satırda yazar.
for db in kargo_en kargo_c; do
  echo "$db: $(psql -d $db -Atc "SELECT string_agg(ad, ', ' ORDER BY ad) FROM musteriler")"
done

# @example harfler
#? Her iki veritabanında aynı Türkçe metne upper, lower ve initcap uygular.
for db in kargo_en kargo_c; do
  psql -d $db -c "SELECT current_database(), upper('çağrı öz'), lower('ÇAĞRI ÖZ'), initcap('çağrı şahin')"
done

# @example desen
#? Her iki veritabanında büyük küçük harf duyarsız karşılaştırmayı (ILIKE, ~*) ve [[:alpha:]] karakter sınıfını dener.
for db in kargo_en kargo_c; do
  psql -d $db -c "SELECT current_database(), 'Çelik' ILIKE 'çelik' AS ilike, 'Çelik' ~ '^[[:alpha:]]+$' AS hepsi_harf, 'Çelik' ~* '^ç' AS regex_buyuk_kucuk"
done

# @example like-indeks
# Her iki veritabanında: 100.000 satır, sıradan bir indeks ve LIKE 'Çel%' sorgusunun planı.
#? Her veritabanına 100.000 satır ekler, ad kolonuna sıradan bir indeks oluşturur, istatistik toplar ve LIKE önek aramasının planını gösterir.
for db in kargo_en kargo_c; do
  psql -d $db -q -c "INSERT INTO musteriler SELECT 'Müşteri ' || g FROM generate_series(1, 100000) g" -c "CREATE INDEX musteriler_ad_idx ON musteriler (ad)" -c "VACUUM ANALYZE musteriler"
  echo "== $db"
  psql -d $db -Atc "EXPLAIN (COSTS OFF) SELECT * FROM musteriler WHERE ad LIKE 'Çel%'"
done

# @example pattern-ops
#? en_US veritabanında ad kolonuna text_pattern_ops ile bir indeks daha oluşturur; bu indeks LIKE önek aramalarında kullanılabilir.
psql -d kargo_en -q -c "CREATE INDEX musteriler_ad_desen_idx ON musteriler (ad text_pattern_ops)" -c "VACUUM ANALYZE musteriler"
#? LIKE önek aramasının planını yeniden gösterir.
psql -d kargo_en -Atc "EXPLAIN (COSTS OFF) SELECT * FROM musteriler WHERE ad LIKE 'Çel%'"
#? ad < 'D' karşılaştırmasının planını gösterir; text_pattern_ops indeksi locale'e göre sıralama karşılaştırmalarında kullanılmaz.
psql -d kargo_en -Atc "EXPLAIN (COSTS OFF) SELECT * FROM musteriler WHERE ad < 'D'"

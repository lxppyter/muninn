# 27.2.2 Viewing Statistics: the track_* settings, counters of the current
# transaction in pg_stat_xact_* before they reach pg_stat_*, the
# stats_fetch_consistency cache inside a transaction and
# pg_stat_clear_snapshot(), resetting counters, and statistics surviving a
# clean restart but not a crash (immediate shutdown).

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/cuzdan/veri > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/cuzdan/veri/postgresql.conf
#? postgresql.conf'un sonuna autovacuum = off ekler; arka planda kendiliğinden vacuum çalışmaz ve sayaçları bozmaz.
echo "autovacuum = off" >> /srv/cuzdan/veri/postgresql.conf
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/cuzdan/veri -l /srv/cuzdan/veri.log start > /dev/null
#? cuzdan veritabanını oluşturur.
psql -q -c "CREATE DATABASE cuzdan"
#? odemeler tablosunu oluşturur.
psql -d cuzdan -q -c "CREATE TABLE odemeler (id serial PRIMARY KEY, tutar numeric)"
#? İstatistik toplamayla ilgili track_ ayarlarını ve stats_fetch_consistency'yi gösterir.
psql -c "SELECT name, setting FROM pg_settings WHERE name LIKE 'track%' OR name = 'stats_fetch_consistency' ORDER BY name"

# @example islem
#? Bir işlem içinde 100 satır ekler; işlem bitmeden pg_stat_xact_user_tables (yalnızca bu işlem) ve pg_stat_user_tables (genel) sayaçlarını okur.
psql -d cuzdan -c "BEGIN" -c "INSERT INTO odemeler (tutar) SELECT 10 FROM generate_series(1, 100)" -c "SELECT n_tup_ins AS islemde FROM pg_stat_xact_user_tables WHERE relname = 'odemeler'" -c "SELECT n_tup_ins AS genel FROM pg_stat_user_tables WHERE relname = 'odemeler'" -c "COMMIT"
#? İşlem bittikten sonra genel sayacı okur.
psql -d cuzdan -c "SELECT n_tup_ins AS genel FROM pg_stat_user_tables WHERE relname = 'odemeler'"

# @example onbellek
# Bir işlem içinde istatistikler ilk okunduğu anda dondurulur.
#? Arka planda bir işlem açar: sayacı okur, 2 saniye bekler, yeniden okur, pg_stat_clear_snapshot() ile önbelleği temizler ve bir daha okur. Çıktı okuma.txt'ye yazılır.
(echo "BEGIN;"; echo "SELECT n_tup_ins AS ilk FROM pg_stat_user_tables WHERE relname = 'odemeler';"; sleep 2; echo "SELECT n_tup_ins AS ikinci FROM pg_stat_user_tables WHERE relname = 'odemeler';"; echo "SELECT pg_stat_clear_snapshot();"; echo "SELECT n_tup_ins AS temizledikten_sonra FROM pg_stat_user_tables WHERE relname = 'odemeler';"; echo "COMMIT;") | psql -d cuzdan > /srv/cuzdan/okuma.txt 2>&1 &
#? Kabuğu 1 saniye bekletir; arka planda açılan oturumun başlamasına zaman tanır.
sleep 1
#? Bu arada başka bir oturumdan 50 satır ekler.
psql -d cuzdan -c "INSERT INTO odemeler (tutar) SELECT 20 FROM generate_series(1, 50)"
#? Arka planda (&) başlatılan komutların bitmesini bekler.
wait
#? Arka plandaki işlemin okuduğu üç değeri gösterir.
cat /srv/cuzdan/okuma.txt

# @example sifirla
#? Yalnızca odemeler tablosunun sayaçlarını sıfırlar.
psql -d cuzdan -c "SELECT pg_stat_reset_single_table_counters('odemeler'::regclass)"
#? Sayacı ve sıfırlama zamanının (stats_reset) dolu olup olmadığını gösterir.
psql -d cuzdan -c "SELECT n_tup_ins, stats_reset IS NOT NULL AS sifirlandi FROM pg_stat_user_tables WHERE relname = 'odemeler'"

# @example yeniden
#? 70 satır ekler.
psql -d cuzdan -q -c "INSERT INTO odemeler (tutar) SELECT 30 FROM generate_series(1, 70)"
#? Sunucuyu fast modda durdurup yeniden başlatır; paylaşılan bellek (shared_buffers) boşalır. Düzgün kapanışta istatistikler diske yazılır.
pg_ctl -D /srv/cuzdan/veri restart -m fast -l /srv/cuzdan/veri.log > /dev/null
#? Yeniden başlatmadan sonra sayacı okur.
psql -d cuzdan -c "SELECT n_tup_ins AS temiz_yeniden_baslatma FROM pg_stat_user_tables WHERE relname = 'odemeler'"
#? Sunucuyu immediate modda durdurur: çökmüş gibi.
pg_ctl -D /srv/cuzdan/veri stop -m immediate > /dev/null
#? Sunucuyu başlatır; açılışta kurtarma yapılır.
pg_ctl -D /srv/cuzdan/veri start -l /srv/cuzdan/veri.log > /dev/null
#? Çökmeden sonra sayacı okur; çökmede istatistikler sıfırlanır.
psql -d cuzdan -c "SELECT n_tup_ins AS cokmeden_sonra FROM pg_stat_user_tables WHERE relname = 'odemeler'"
#? Tablodaki gerçek satır sayısını gösterir; veri yerindedir, yalnızca sayaçlar sıfırlanmıştır.
psql -d cuzdan -c "SELECT count(*) AS satirlar FROM odemeler"

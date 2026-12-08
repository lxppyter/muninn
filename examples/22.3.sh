# 22.3 Template Databases: what template1 passes on, a custom template for
# every branch, IS_TEMPLATE and ALLOW_CONNECTIONS, the "being accessed by other
# users" error, and rebuilding template1 from template0.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; varsayılan olarak yerel bağlantılar parolasız (trust) kabul edilir. Çıktısı ve hataları gizlenir.
initdb -D /srv/foto/data > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/foto/data/postgresql.conf
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/foto/data -l /srv/foto/sunucu.log start > /dev/null
#? Veritabanı oluşturabilen (CREATEDB) yonetici rolünü oluşturur.
psql -q -c "CREATE USER yonetici CREATEDB"
#? Kurulumun bittiğini gösteren bir mesaj yazar.
echo hazır

# @example template1
# template1'e eklenen her şey, sonra oluşturulan veritabanlarına kopyalanır.
#? template1'e bağlanıp pg_trgm eklentisini kurar ve bir tablo oluşturur.
psql -q -d template1 -c "CREATE EXTENSION pg_trgm" \
  -c "CREATE TABLE deneme (not_metni text)"
#? stok veritabanını oluşturur; şablon verilmediği için template1 kopyalanır.
psql -q -c "CREATE DATABASE stok"
#? postgres ve stok veritabanlarında pg_trgm eklentisi ve deneme tablosu var mı, bakar.
for db in postgres stok; do
  psql -d $db -Atc "SELECT current_database() || ': pg_trgm ' ||
    CASE WHEN EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_trgm') THEN 'var' ELSE 'yok' END ||
    ', deneme tablosu ' || CASE WHEN to_regclass('public.deneme') IS NULL THEN 'yok' ELSE 'var' END"
done

# @example yeniden
#? template1'i temizler: önce şablon işaretini kaldırır (şablon veritabanı silinemez), template1'i siler ve template0'dan yeniden oluşturur.
psql <<'SQL'
ALTER DATABASE template1 IS_TEMPLATE false;
DROP DATABASE template1;
CREATE DATABASE template1 TEMPLATE template0 IS_TEMPLATE true;
SQL
#? stok2 veritabanını yeni template1'den oluşturur.
psql -q -c "CREATE DATABASE stok2"
#? stok2'de deneme tablosu var mı, bakar.
psql -d stok2 -Atc "SELECT current_database() || ': deneme tablosu ' || CASE WHEN to_regclass('public.deneme') IS NULL THEN 'yok' ELSE 'var' END"

# @example sablon error
# Şubeler için hazır bir şablon veritabanı.
#? sablon_studyo veritabanını oluşturur.
psql -q -c "CREATE DATABASE sablon_studyo"
#? sablon_studyo'da iki tablo oluşturur ve paketler tablosunu doldurur.
psql -q -d sablon_studyo <<'SQL'
CREATE TABLE cekimler (id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY, musteri text, tarih date);
CREATE TABLE paketler (ad text PRIMARY KEY, fiyat numeric);
INSERT INTO paketler VALUES ('vesikalık', 250), ('düğün', 18000), ('ürün', 3500);
SQL
#? yonetici olarak sablon_studyo'dan kopya almayı dener; şablon işaretli olmayan bir veritabanını yalnızca süper kullanıcı veya sahibi kopyalayabilir.
psql -U yonetici -d postgres -c "CREATE DATABASE sube_kadikoy TEMPLATE sablon_studyo"

# @example is-template
#? sablon_studyo'yu şablon olarak işaretler (IS_TEMPLATE true).
psql -q -c "ALTER DATABASE sablon_studyo IS_TEMPLATE true"
#? yonetici olarak kopyayı yeniden dener; CREATEDB hakkı olan herkes şablonu kopyalayabilir.
psql -U yonetici -d postgres -c "CREATE DATABASE sube_kadikoy TEMPLATE sablon_studyo"
#? Yeni şubenin veritabanında şablondan gelen paketleri listeler.
psql -d sube_kadikoy -c "SELECT ad, fiyat FROM paketler ORDER BY fiyat"

# @example baglanti error
#? sablon_studyo'ya bağlanıp 9 saniye bekleyen bir oturumu arka planda açar.
psql -d sablon_studyo -c "SELECT pg_sleep(9)" > /dev/null &
#? Kabuğu 1 saniye bekletir; arka planda açılan oturumun başlamasına zaman tanır.
sleep 1
#? sablon_studyo'dan kopya almayı dener; kopyalama sırasında şablona başka oturum bağlı olmamalıdır.
psql -c "CREATE DATABASE sube_besiktas TEMPLATE sablon_studyo"
#? Bir önceki psql'in çıkış kodunu status değişkenine saklar.
status=$?
#? Arka planda (&) başlatılan komutların bitmesini bekler.
wait
#? Kutuyu saklanan çıkış koduyla bitirir; böylece kutunun sonucu asıl denenen komutun sonucudur.
exit $status

# @example allow-connections
#? sablon_studyo'ya yeni bağlantıları kapatır (ALLOW_CONNECTIONS false); şablon olarak kullanılmaya devam eder.
psql -q -c "ALTER DATABASE sablon_studyo ALLOW_CONNECTIONS false"
#? sablon_studyo'ya bağlanmayı dener; bağlantılar kapalı.
psql -d sablon_studyo -c "SELECT 1"
#? Kopyayı yeniden dener; artık kimse şablona bağlanamadığı için kopya alınır.
psql -c "CREATE DATABASE sube_besiktas TEMPLATE sablon_studyo"
#? Şablonların şablon işaretini (datistemplate) ve bağlanmaya açık olup olmadığını (datallowconn) gösterir.
psql -c "SELECT datname, datistemplate, datallowconn FROM pg_database WHERE datname LIKE 'template%' OR datname LIKE 'sablon%' ORDER BY datname"

# @example sil error
#? sablon_studyo'yu silmeyi dener; şablon işaretli bir veritabanı silinemez.
psql -c "DROP DATABASE sablon_studyo"

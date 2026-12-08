# 18.0 Reading the command-line examples: psql options, heredocs,
# ON_ERROR_STOP and exit codes, and the shell pieces used in Part III.

# @example kur
#? /srv/sayfa/data dizininde yeni bir veritabanı kümesi (cluster) oluşturur; çıktısını ve hata mesajlarını gizler.
initdb -D /srv/sayfa/data > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/sayfa/data/postgresql.conf
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı sunucu.log dosyasına yazılır.
pg_ctl -D /srv/sayfa/data -l /srv/sayfa/sunucu.log start > /dev/null
#? magaza veritabanını oluşturur. -q, psql'in CREATE DATABASE gibi bilgi mesajlarını bastırır.
psql -q -c "CREATE DATABASE magaza"
#? magaza veritabanına bağlanıp kitaplar tablosunu oluşturur ve iki satır ekler. Her -c sırayla, ayrı bir komut olarak çalışır.
psql -q -d magaza -c "CREATE TABLE kitaplar (id int PRIMARY KEY, baslik text, stok int)" \
  -c "INSERT INTO kitaplar VALUES (1, 'Kuyucaklı Yusuf', 12), (2, 'Tutunamayanlar', 4)"
#? Kurulumun bittiğini gösteren bir mesaj yazar.
echo "sunucu hazır"

# @example c
#? magaza veritabanına bağlanır, tek bir sorgu çalıştırır, sonucu tablo biçiminde yazar ve çıkar.
psql -d magaza -c "SELECT * FROM kitaplar ORDER BY id"

# @example at
#? -A hizasız çıktı, -t yalnızca satırlar (başlık ve satır sayısı olmadan), -c sorgu demektir. Kolonlar | ile ayrılır; betiklerde işlemek kolaydır.
psql -d magaza -Atc "SELECT baslik, stok FROM kitaplar ORDER BY id"

# @example heredoc
#? <<'SQL' ile SQL satırına kadar olan satırları psql'e girdi olarak verir; psql komutları sırayla çalıştırır.
psql -d magaza <<'SQL'
UPDATE kitaplar SET stok = stok - 1 WHERE id = 1;
SELECT baslik, stok FROM kitaplar WHERE id = 1;
SQL

# @example devam
#? İlk INSERT hata verir, ama psql varsayılan olarak durmaz ve sonraki SELECT'i de çalıştırır.
psql -d magaza <<'SQL'
INSERT INTO kitaplar VALUES (1, 'Çift kayıt', 1);
SELECT count(*) AS kitap FROM kitaplar;
SQL
#? Bir önceki komutun (psql) çıkış kodunu yazar; 0 başarı demektir.
echo "çıkış kodu: $?"

# @example dur
#? -v ON_ERROR_STOP=1 ile psql ilk hatada durur: SELECT çalışmaz ve psql sıfırdan farklı bir çıkış koduyla çıkar.
psql -v ON_ERROR_STOP=1 -d magaza <<'SQL'
INSERT INTO kitaplar VALUES (1, 'Çift kayıt', 1);
SELECT count(*) AS kitap FROM kitaplar;
SQL
#? psql'in çıkış kodunu yazar.
echo "çıkış kodu: $?"

# @example meta
#? \dt meta-komutunu çalıştırır ve tabloları listeler. Tek tırnak, kabuğun ters bölüyü yorumlamasını önler.
psql -d magaza -c '\dt'

# @example kabuk
#? postgres ve magaza veritabanlarına sırayla bağlanıp her birinde current_database() sorar; $db döngü değişkenidir.
for db in postgres magaza; do
  psql -d $db -Atc "SELECT current_database()"
done
#? 2 saniye uyuyan bir oturumu arka planda (&) başlatır; çıktısı atılır ve kabuk beklemeden sonraki satıra geçer.
psql -d magaza -c "SELECT pg_sleep(2)" > /dev/null &
#? Kabuğu 1 saniye bekletir; arka planda açılan oturumun başlamasına zaman tanır.
sleep 1
#? pg_stat_activity'de bekleme olayı PgSleep olan, yani pg_sleep içinde bekleyen oturumları sayar.
psql -Atc "SELECT count(*) || ' oturum uyuyor' FROM pg_stat_activity WHERE wait_event = 'PgSleep'"
#? Arka planda (&) başlatılan komutların bitmesini bekler.
wait
#? Sunucu logunda bu ifadenin geçtiği satırların sayısını yazar.
grep -c "database system is ready" /srv/sayfa/sunucu.log

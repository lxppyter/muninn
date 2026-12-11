# psql 1: connecting and the most used options, run for real in the shell container.
# Hızlı Kargo: a test server, a kargo database, connections by name, string, URI and
# environment, -c as one transaction, exit codes, script-friendly output.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; çıktısı gizlenir.
initdb -D /srv/kargo/data > /dev/null
#? Sunucuyu başlatır; -l log dosyasını verir, -w hazır olmasını bekler.
pg_ctl -D /srv/kargo/data -l /srv/kargo/sunucu.log -w start > /dev/null
#? kargo veritabanını oluşturur.
createdb kargo
#? kargo veritabanında gönderiler tablosunu oluşturup üç satır ekler; -q bilgi mesajlarını susturur.
psql -q -d kargo -c "CREATE TABLE gonderiler (no int PRIMARY KEY, sehir text, durum text)" -c "INSERT INTO gonderiler VALUES (1, 'İzmir', 'yolda'), (2, 'Ankara', 'teslim'), (3, 'Van', 'yolda')"

# @example varsayilan
#? Hiçbir bağlantı seçeneği vermeden bağlanır ve kim olarak, hangi veritabanına bağlandığını sorar.
psql -c "SELECT current_user, current_database()"

# @example olmayan-db
#? Olmayan bir veritabanına bağlanmayı dener.
psql -d kargo_arsiv -c "SELECT 1"
#? Bir önceki komutun çıkış kodunu yazar.
echo "çıkış kodu: $?"

# @example dize
#? Veritabanı adı yerine bir bağlantı dizesi (conninfo) verir.
psql "dbname=kargo application_name=gunluk_rapor" -c "SELECT current_database(), current_setting('application_name')"
#? Aynı bağlantıyı URI biçiminde, TCP/IP üzerinden yapar.
psql postgresql://postgres@127.0.0.1:5432/kargo -c "SELECT current_database(), inet_server_addr()"

# @example ortam
#? Bağlantı bilgilerini ortam değişkenleriyle verir; yalnızca bu komut için geçerlidir.
PGDATABASE=kargo PGAPPNAME=gece_isi psql -c "SELECT current_database(), current_setting('application_name')"

# @example c-tek-islem
#? Tek bir -c içinde iki komut gönderir; ikincisi hata verir.
psql -d kargo -c "INSERT INTO gonderiler VALUES (4, 'Bursa', 'yolda'); SELECT 1/0"
#? Ayrı -c seçenekleriyle aynı iki komutu gönderir.
psql -d kargo -c "INSERT INTO gonderiler VALUES (5, 'Bursa', 'yolda')" -c "SELECT 1/0"
#? Hangi satırların kaldığını gösterir.
psql -d kargo -c "SELECT no, sehir FROM gonderiler WHERE sehir = 'Bursa'"

# @example c-karisik error
#? Aynı -c içinde bir SQL komutu ile bir meta-komutu karıştırır.
psql -d kargo -c "SELECT count(*) FROM gonderiler; \dt"

# @example betik-cikti
#? Varsayılan, hizalı çıktı.
psql -d kargo -c "SELECT no, sehir FROM gonderiler WHERE durum = 'yolda'"
#? -A hizalamayı, -t başlık ve satır sayısını kapatır; çıktı bir betikte kolayca okunur.
psql -d kargo -At -c "SELECT no, sehir FROM gonderiler WHERE durum = 'yolda'"
#? CSV biçiminde çıktı.
psql -d kargo --csv -c "SELECT no, sehir FROM gonderiler WHERE durum = 'yolda'"

# @example dongu
#? Yoldaki gönderilerin numaralarını -At ile alır ve kabukta tek tek işler.
for no in $(psql -d kargo -At -c "SELECT no FROM gonderiler WHERE durum = 'yolda' ORDER BY no"); do
  echo "gönderi $no için SMS kuyruğa alındı"
done

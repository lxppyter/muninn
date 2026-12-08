# 20.1 The pg_hba.conf File: first match wins, reload, pg_hba_file_rules,
# and a typo that keeps the old rules.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; yerel (Unix soketi) bağlantılar için trust yöntemini kullanır. Çıktısı ve hataları gizlenir.
initdb -D /srv/otel/data --auth-local=trust > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/otel/data/postgresql.conf
#? pg_hba.conf'u baştan yazar: postgres yerel soketten parolasız girer, resepsiyon 127.0.0.1'den yalnızca otel veritabanına girer, 127.0.0.1'den gelen diğer her bağlantı reddedilir. Satırlar yukarıdan aşağı okunur; bağlantıya uyan ilk satır kullanılır.
cat > /srv/otel/data/pg_hba.conf <<'HBA'
# TYPE  DATABASE  USER        ADDRESS        METHOD
local   all       postgres                   trust
host    otel      resepsiyon  127.0.0.1/32   trust
host    all       all         127.0.0.1/32   reject
HBA
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/otel/data -l /srv/otel/sunucu.log start > /dev/null
#? resepsiyon ve muhasebe rollerini ve otel veritabanını oluşturur.
psql -q -c "CREATE ROLE resepsiyon LOGIN" -c "CREATE ROLE muhasebe LOGIN" -c "CREATE DATABASE otel"
#? pg_hba_file_rules, pg_hba.conf'taki kuralları sunucunun okuduğu hâliyle, satır numaralarıyla gösterir.
psql -c "SELECT line_number AS satir, type, database, user_name, address, auth_method FROM pg_hba_file_rules ORDER BY line_number"

# @example resepsiyon
#? resepsiyon rolüyle 127.0.0.1 üzerinden otel veritabanına bağlanır; 2. kurala uyar.
psql -h 127.0.0.1 -U resepsiyon -d otel -Atc "SELECT current_user || ' → ' || current_database()"

# @example resepsiyon-postgres error
#? resepsiyon rolüyle postgres veritabanına bağlanmayı dener; uyan ilk kural reject satırıdır.
psql -h 127.0.0.1 -U resepsiyon -d postgres -c "SELECT 1"

# @example muhasebe error
#? muhasebe rolüyle otel veritabanına bağlanmayı dener; muhasebe için kural yok, reject satırına düşer.
psql -h 127.0.0.1 -U muhasebe -d otel -c "SELECT 1"

# @example ipv6 error
#? IPv6 yerel adresinden (::1) bağlanmayı dener; pg_hba.conf'ta bu adresi kapsayan bir satır yok.
psql -h ::1 -U resepsiyon -d otel -c "SELECT 1"

# @example sona-ekle error
#? muhasebe için bir trust satırını pg_hba.conf'un sonuna, yani reject satırının altına ekler.
echo "host    otel      muhasebe    127.0.0.1/32   trust" >> /srv/otel/data/pg_hba.conf
#? Kuralları satır numaralarıyla yeniden gösterir; yeni satır en sonda.
psql -c "SELECT line_number AS satir, database, user_name, auth_method FROM pg_hba_file_rules ORDER BY line_number"
#? pg_reload_conf() sunucuya ayar dosyalarını (pg_hba.conf ve pg_ident.conf dahil) yeniden okumasını söyler (SIGHUP sinyali); başarılıysa t döner.
psql -Atc "SELECT pg_reload_conf()"
#? Kabuğu 1 saniye bekletir; sunucunun ayar dosyalarını yeniden okumasına zaman tanır.
sleep 1
#? muhasebe ile yeniden bağlanmayı dener; reject satırı daha önce geldiği için yeni satıra hiç sıra gelmez.
psql -h 127.0.0.1 -U muhasebe -d otel -c "SELECT 1"

# @example siraya-koy
#? pg_hba.conf'u baştan yazar: muhasebe satırı bu kez reject satırının üstüne yazılır. Satırlar yukarıdan aşağı okunur; bağlantıya uyan ilk satır kullanılır.
cat > /srv/otel/data/pg_hba.conf <<'HBA'
# TYPE  DATABASE  USER        ADDRESS        METHOD
local   all       postgres                   trust
host    otel      resepsiyon  127.0.0.1/32   trust
host    otel      muhasebe    127.0.0.1/32   trust
host    all       all         127.0.0.1/32   reject
HBA
#? pg_reload_conf() sunucuya ayar dosyalarını (pg_hba.conf ve pg_ident.conf dahil) yeniden okumasını söyler (SIGHUP sinyali); başarılıysa t döner.
psql -Atc "SELECT pg_reload_conf()"
#? Kabuğu 1 saniye bekletir; sunucunun ayar dosyalarını yeniden okumasına zaman tanır.
sleep 1
#? muhasebe ile otel veritabanına bağlanır; artık kendi satırına uyar.
psql -h 127.0.0.1 -U muhasebe -d otel -Atc "SELECT current_user || ' → ' || current_database()"

# @example yazim-hatasi
#? sed ile muhasebe satırındaki trust kelimesini yanlış yazılmış trsut ile değiştirir.
sed -i 's/muhasebe    127.0.0.1\/32   trust/muhasebe    127.0.0.1\/32   trsut/' /srv/otel/data/pg_hba.conf
#? pg_hba_file_rules'ta hatalı satırı ve error kolonundaki hata mesajını gösterir.
psql -c "SELECT line_number AS satir, user_name, auth_method, error FROM pg_hba_file_rules WHERE error IS NOT NULL OR user_name = '{muhasebe}'"
#? pg_reload_conf() sunucuya ayar dosyalarını (pg_hba.conf ve pg_ident.conf dahil) yeniden okumasını söyler (SIGHUP sinyali); başarılıysa t döner.
psql -Atc "SELECT pg_reload_conf()"
#? Kabuğu 1 saniye bekletir; sunucunun ayar dosyalarını yeniden okumasına zaman tanır.
sleep 1
#? Sunucu logunun son 3 LOG veya WARNING satırını gösterir; hatalı dosya yüklenmez.
grep -oE "(LOG|WARNING):.*" /srv/otel/sunucu.log | tail -n 3
#? muhasebe ile bağlanır; sunucu eski kuralları kullanmaya devam ettiği için bağlantı kurulur.
psql -h 127.0.0.1 -U muhasebe -d otel -Atc "SELECT 'muhasebe hâlâ bağlanabiliyor'"

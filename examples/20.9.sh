# 20.9 Peer Authentication: the operating-system user on the local socket
# becomes the database identity, with no password.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; yerel (Unix soketi) bağlantılar için peer yöntemini kullanır. Çıktısı ve hataları gizlenir.
initdb -D /srv/kargo/data --auth-local=peer > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/kargo/data/postgresql.conf
#? pg_hba.conf'u baştan yazar: yerel soketten gelen her bağlantı peer ile doğrulanır.
cat > /srv/kargo/data/pg_hba.conf <<'HBA'
# TYPE  DATABASE  USER  METHOD
local   all       all   peer
HBA
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/kargo/data -l /srv/kargo/sunucu.log start > /dev/null
#? deploy ve ahmet rollerini oluşturur.
psql -q -c "CREATE ROLE deploy LOGIN" -c "CREATE ROLE ahmet LOGIN"
#? pg_hba_file_rules, pg_hba.conf'taki kuralları sunucunun okuduğu hâliyle, satır numaralarıyla gösterir.
psql -c "SELECT line_number AS satir, type, database, user_name, auth_method FROM pg_hba_file_rules"

# @example deploy
#? İşletim sistemi kullanıcısı deploy olarak (sudo -u) bağlanır; -U verilmediği için rol adı da deploy olur. system_user doğrulama yöntemini ve kimliği gösterir.
sudo -u deploy psql -d postgres -Atc "SELECT current_user, system_user"

# @example ahmet-deploy error
#? ahmet olarak deploy rolüyle bağlanmayı dener; peer işletim sistemi adının rol adıyla aynı olmasını ister.
sudo -u ahmet psql -d postgres -U deploy -c "SELECT 1"

# @example ayse error
#? ayse olarak bağlanmayı dener; ayse adında bir rol yok.
sudo -u ayse psql -d postgres -c "SELECT 1"

# @example log
#? Sunucu logundaki FATAL, DETAIL ve LOG satırlarını alır, açılış mesajlarını dışarıda bırakır ve son satırları gösterir; reddin gerçek sebebi DETAIL satırındadır.
grep -oE "(FATAL|DETAIL|LOG):.*" /srv/kargo/sunucu.log | grep -vE "database system|listening|starting|ready" | tail -n 4

# @example tcp error
#? deploy olarak 127.0.0.1 üzerinden, yani TCP/IP ile bağlanmayı dener; pg_hba.conf'ta TCP/IP için bir kural yok.
sudo -u deploy psql -h 127.0.0.1 -d postgres -c "SELECT 1"

# @example host-peer
#? pg_hba.conf'a TCP/IP (host) için bir peer satırı ekler.
cat >> /srv/kargo/data/pg_hba.conf <<'HBA'
host    all       all   127.0.0.1/32  peer
HBA
#? pg_reload_conf() sunucuya ayar dosyalarını (pg_hba.conf ve pg_ident.conf dahil) yeniden okumasını söyler (SIGHUP sinyali); başarılıysa t döner.
psql -Atc "SELECT pg_reload_conf()"
#? Kabuğu 1 saniye bekletir; sunucunun ayar dosyalarını yeniden okumasına zaman tanır.
sleep 1
#? Yeni satırı ve error kolonunu gösterir; peer yalnızca yerel bağlantılarda desteklenir.
psql -c "SELECT line_number AS satir, auth_method, error FROM pg_hba_file_rules WHERE line_number > 2"
#? Sunucu logunda peer satırının hatasını ve dosyanın yeniden yüklenmediğini gösteren satırları bulur.
grep -oE "(LOG|CONTEXT):.*" /srv/kargo/sunucu.log | grep -E "peer|not reloaded|line 3" | tail -n 3

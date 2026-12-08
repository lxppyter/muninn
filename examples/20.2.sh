# 20.2 User Name Maps: operating-system users mapped to database roles with
# pg_ident.conf, peer authentication on the local socket.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; yerel (Unix soketi) bağlantılar için peer yöntemini kullanır. Çıktısı ve hataları gizlenir.
initdb -D /srv/vet/data --auth-local=peer > /dev/null 2>&1
#? postgresql.conf'un sonuna log_line_prefix = '' ekler; log satırları önek (tarih, süreç numarası) olmadan yazılır, örnek çıktıları sade kalır.
echo "log_line_prefix = ''" >> /srv/vet/data/postgresql.conf
#? pg_hba.conf'u baştan yazar: postgres yerel soketten peer ile girer; diğer herkes peer ile ve klinik eşlemesi (map=klinik) üzerinden girer.
cat > /srv/vet/data/pg_hba.conf <<'HBA'
# TYPE  DATABASE  USER      METHOD
local   all       postgres  peer
local   all       all       peer map=klinik
HBA
#? pg_ident.conf'a klinik eşlemesini yazar: işletim sistemi kullanıcısı deploy uygulama rolü olarak, ahmet hem ahmet hem rapor rolü olarak bağlanabilir.
cat > /srv/vet/data/pg_ident.conf <<'IDENT'
# MAP   SYSTEM-USER  PG-USER
klinik  deploy       uygulama
klinik  ahmet        ahmet
klinik  ahmet        rapor
IDENT
#? Sunucuyu bu veri diziniyle başlatır; sunucunun kendi log çıktısı -l ile verilen dosyaya yazılır.
pg_ctl -D /srv/vet/data -l /srv/vet/sunucu.log start > /dev/null
#? uygulama, rapor, ahmet ve ayse rollerini oluşturur.
psql -q -c "CREATE ROLE uygulama LOGIN" -c "CREATE ROLE rapor LOGIN" -c "CREATE ROLE ahmet LOGIN" -c "CREATE ROLE ayse LOGIN"
#? pg_ident_file_mappings, pg_ident.conf'taki eşlemeleri sunucunun okuduğu hâliyle, satır numaralarıyla gösterir.
psql -c "SELECT line_number AS satir, map_name, sys_name, pg_username FROM pg_ident_file_mappings ORDER BY line_number"

# @example deploy
#? İşletim sistemi kullanıcısı deploy olarak (sudo -u) uygulama rolüyle bağlanır; klinik eşlemesi buna izin verir.
sudo -u deploy psql -d postgres -U uygulama -Atc "SELECT 'işletim sistemi: deploy → rol: ' || current_user"

# @example deploy-rapor error
#? deploy olarak rapor rolüyle bağlanmayı dener; deploy için böyle bir eşleme yok.
sudo -u deploy psql -d postgres -U rapor -c "SELECT 1"

# @example log
#? Sunucu logundaki FATAL, DETAIL ve LOG satırlarını alır, açılış mesajlarını dışarıda bırakır ve son satırları gösterir; reddin gerçek sebebi DETAIL satırındadır.
grep -oE "(FATAL|DETAIL|LOG):.*" /srv/vet/sunucu.log | grep -vE "database system|listening|starting|ready" | tail -n 3

# @example ahmet
#? ahmet olarak ahmet rolüyle bağlanır.
sudo -u ahmet psql -d postgres -U ahmet -Atc "SELECT current_user"
#? ahmet olarak rapor rolüyle bağlanır; bir işletim sistemi kullanıcısı birden fazla role eşlenebilir.
sudo -u ahmet psql -d postgres -U rapor -Atc "SELECT current_user"

# @example ayse error
#? ayse olarak ayse rolüyle bağlanmayı dener; klinik eşlemesinde ayse için satır yok.
sudo -u ayse psql -d postgres -U ayse -c "SELECT 1"

# @example regex
#? pg_ident.conf'a düzenli ifadeli bir satır ekler: her işletim sistemi kullanıcısı kendi adındaki role eşlenir (\1 yakalanan adı verir).
echo 'klinik  /^(.*)$     \1' >> /srv/vet/data/pg_ident.conf
#? pg_reload_conf() sunucuya ayar dosyalarını (pg_hba.conf ve pg_ident.conf dahil) yeniden okumasını söyler (SIGHUP sinyali); başarılıysa t döner.
psql -Atc "SELECT pg_reload_conf()"
#? Kabuğu 1 saniye bekletir; sunucunun ayar dosyalarını yeniden okumasına zaman tanır.
sleep 1
#? ayse olarak yeniden bağlanır; artık yeni satıra uyar.
sudo -u ayse psql -d postgres -U ayse -Atc "SELECT current_user"

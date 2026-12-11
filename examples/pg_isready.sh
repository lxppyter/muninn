# pg_isready: is the server accepting connections? Answered with an exit code.
# Market: a deploy script and a monitor ask before connecting.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; log satırları önek olmadan yazılır.
initdb -D /srv/market/data > /dev/null
echo "log_line_prefix = ''" >> /srv/market/data/postgresql.conf
#? Sunucuyu başlatır ve hazır olmasını bekler.
pg_ctl -D /srv/market/data -l /srv/market/sunucu.log -w start > /dev/null

# @example acik
#? Sunucu açıkken.
pg_isready
echo "çıkış kodu: $?"

# @example yanlis-kullanici
#? Var olmayan bir kullanıcı ve veritabanıyla sorar: cevap yine "kabul ediyor".
pg_isready -U olmayan_kullanici -d olmayan_db
echo "çıkış kodu: $?"
#? Ama sunucunun log'una başarısız bir bağlantı denemesi düştü.
grep -c 'FATAL:  role "olmayan_kullanici" does not exist' /srv/market/sunucu.log

# @example kapali
#? Sunucuyu durdurur ve tekrar sorar; -t 2 en fazla 2 saniye bekler.
pg_ctl -D /srv/market/data -w stop > /dev/null
pg_isready -t 2
echo "çıkış kodu: $?"

# @example reddediyor
#? Sunucuyu, sorgu kabul etmeyen bir bekleme sunucusu olarak başlatır: standby.signal var, hot_standby kapalı.
touch /srv/market/data/standby.signal
echo "hot_standby = off" >> /srv/market/data/postgresql.conf
pg_ctl -D /srv/market/data -l /srv/market/sunucu.log start > /dev/null
sleep 2
pg_isready
echo "çıkış kodu: $?"

# @example gecersiz
#? Var olmayan bir bağlantı parametresi: bağlantı hiç denenmez.
pg_isready -d "bilinmeyen=1"
echo "çıkış kodu: $?"

# @example bekle
#? Sunucuyu normal hâline döndürür ama başlamasını beklemez.
pg_ctl -D /srv/market/data -m fast -w stop > /dev/null
rm /srv/market/data/standby.signal
sed -i '/^hot_standby = off/d' /srv/market/data/postgresql.conf
pg_ctl -D /srv/market/data -l /srv/market/sunucu.log start > /dev/null
#? Bir dağıtım betiğindeki gibi: sunucu hazır olana kadar en fazla 30 kez, saniyede bir sorar; -q mesaj yazmaz.
for i in $(seq 1 30); do pg_isready -q && break; sleep 1; done
pg_isready

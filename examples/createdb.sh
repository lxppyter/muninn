# createdb, createuser, dropdb, dropuser: wrappers around CREATE/DROP DATABASE
# and CREATE/DROP ROLE. Berber: a chain of barber shops, one database per
# branch. -e shows the SQL each tool sends.

# @example kur
#? Yeni bir veritabanı kümesi oluşturur; çıktısı gizlenir.
initdb -D /srv/berber/data > /dev/null
#? Sunucuyu başlatır ve hazır olmasını bekler.
pg_ctl -D /srv/berber/data -l /srv/berber/sunucu.log -w start > /dev/null

# @example createuser
#? Giriş yapabilen, veritabanı oluşturabilen, en fazla 5 bağlantılı bir rol; ve giriş yapamayan bir grup rolü.
createuser -e -d -c 5 sube_yonetici
createuser -e -L kasiyerler
#? Bir rolü oluştururken gruba üye yapar.
createuser -e -g kasiyerler ayse

# @example createdb
#? sube_yonetici'ye ait, açıklamalı bir veritabanı.
createdb -e -O sube_yonetici kadikoy "Kadıköy şubesi randevuları"
#? Şablon ve yerel ayar sağlayıcısı vererek.
createdb -e -T template0 --locale-provider=builtin --locale=C.UTF-8 besiktas
psql -c '\l kadikoy|besiktas' | cut -c1-80

# @example sablon-dolu
#? Bir oturum template1'e bağlıyken template1 şablon olarak kullanılamaz.
psql -q -d template1 -c "SELECT pg_sleep(10)" > /dev/null &
sleep 1
createdb -T template1 uskudar
echo "çıkış kodu: $?"
wait

# @example dropdb-bagli
#? Bir oturum kadikoy'a bağlıyken silmeyi dener.
psql -q -d kadikoy -c "SELECT pg_sleep(15)" > /dev/null 2>&1 &
sleep 1
dropdb kadikoy
echo "çıkış kodu: $?"

# @example dropdb-force
#? -f önce bağlantıları sonlandırmayı dener, sonra siler.
dropdb -e -f kadikoy
wait
#? --if-exists: yoksa hata değil, uyarı.
dropdb --if-exists kadikoy
echo "çıkış kodu: $?"

# @example dropuser error
#? besiktas'ın sahibini sube_yonetici yapar ve rolü silmeyi dener.
psql -q -c "ALTER DATABASE besiktas OWNER TO sube_yonetici"
dropuser sube_yonetici

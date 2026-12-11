# pg_ctl: what 18.3 and 18.5 did not cover. status and its exit codes,
# reload, options kept in postmaster.opts, restart from another directory,
# start without waiting, promote.
# Kitapçı: the bookshop's DBA runs the server by hand on a small machine.

# @example kur
#? pg_ctl initdb, initdb'yi çağırır; -o ile initdb seçenekleri verilir.
pg_ctl initdb -D /srv/kitapci/data -o "--auth-local=peer --auth-host=scram-sha-256" > /dev/null
echo "log_line_prefix = ''" >> /srv/kitapci/data/postgresql.conf

# @example durum-kapali
#? Sunucu çalışmıyor.
pg_ctl status -D /srv/kitapci/data
echo "çıkış kodu: $?"

# @example durum-yok
#? Erişilebilir bir veri dizini yok.
pg_ctl status -D /srv/kitapci/olmayan
echo "çıkış kodu: $?"

# @example baslat-o
#? -o seçenekleri doğrudan postgres'e gider: port 5433, en fazla 20 bağlantı.
pg_ctl -D /srv/kitapci/data -l /srv/kitapci/sunucu.log -o "-p 5433 -N 20" start > /dev/null
pg_ctl status -D /srv/kitapci/data > /srv/kitapci/durum.txt
echo "çıkış kodu: $?"
sed -E 's/PID: [0-9]+/PID: N/' /srv/kitapci/durum.txt
#? Seçenekler postmaster.opts dosyasında saklanır.
cat /srv/kitapci/data/postmaster.opts

# @example restart
#? restart, -o verilmezse postmaster.opts'taki seçenekleri yeniden kullanır.
pg_ctl -D /srv/kitapci/data -l /srv/kitapci/sunucu.log restart > /dev/null
psql -p 5433 -Atc "SELECT current_setting('port'), current_setting('max_connections')"

# @example reload
#? Ayar dosyasını değiştirir ve yeniden yükletir: reload sunucuya SIGHUP gönderir.
echo "work_mem = '16MB'" >> /srv/kitapci/data/postgresql.conf
pg_ctl -D /srv/kitapci/data reload
sleep 1
grep -E 'received SIGHUP|"work_mem" changed' /srv/kitapci/sunucu.log
psql -p 5433 -Atc "SHOW work_mem"

# @example goreli
#? Sunucuyu göreli bir yolla başlatır.
pg_ctl -D /srv/kitapci/data -w stop > /dev/null
cd /srv/kitapci
pg_ctl -D data -l sunucu.log -o "-p 5433" start > /dev/null
#? Başka bir dizinden restart: postmaster.opts'taki göreli yol artık başka bir yeri gösteriyor.
cd /tmp
pg_ctl -D /srv/kitapci/data -l /srv/kitapci/sunucu.log restart 2>&1 | tail -3
echo "çıkış kodu: ${PIPESTATUS[0]}"
cat /srv/kitapci/data/postmaster.opts
#? Sunucunun log'u: /tmp altında "data" diye bir veri dizini yok.
tail -2 /srv/kitapci/sunucu.log

# @example promote
#? Sunucuyu mutlak yolla başlatır ve ondan bir bekleme sunucusu kurar (-R: standby.signal ve bağlantı ayarı).
pg_ctl -D /srv/kitapci/data -l /srv/kitapci/sunucu.log -o "-p 5433" start > /dev/null
sed -i "1i host replication all 127.0.0.1/32 trust" /srv/kitapci/data/pg_hba.conf
pg_ctl -D /srv/kitapci/data reload > /dev/null
pg_basebackup -h 127.0.0.1 -p 5433 -D /srv/kitapci/yedek -R
pg_ctl -D /srv/kitapci/yedek -l /srv/kitapci/yedek.log -o "-p 5434" start > /dev/null
psql -p 5434 -Atc "SELECT pg_is_in_recovery()"
#? Bekleme sunucusunu birincil yapar; -w ile işlem bitene kadar bekler.
pg_ctl -D /srv/kitapci/yedek promote
psql -p 5434 -Atc "SELECT pg_is_in_recovery()"
test -e /srv/kitapci/yedek/standby.signal || echo "standby.signal silindi"
#? Promote yeni bir zaman çizgisi (timeline) başlattı; eski birincil hâlâ 1'de.
psql -p 5434 -qAtc "CHECKPOINT" -c "SELECT 'yeni birincil: ' || timeline_id FROM pg_control_checkpoint()"
psql -p 5433 -Atc "SELECT 'eski birincil: ' || timeline_id FROM pg_control_checkpoint()"

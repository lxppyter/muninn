# pg_controldata (+ pg_resetwal): reading the control file, and why
# pg_resetwal is a last resort.
# Sigorta: an insurance company's DBA checks a server that would not come back.

# @example kur
#? Deneme kümesi ve bir tablo.
initdb -D /srv/sigorta/data > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/sigorta/data/postgresql.conf
pg_ctl -D /srv/sigorta/data -l /srv/sigorta/sunucu.log -w start > /dev/null
psql -qc "CREATE TABLE police (id int PRIMARY KEY, musteri text)" -c "INSERT INTO police SELECT g, 'müşteri ' || g FROM generate_series(1, 1000) g" -c "CHECKPOINT"

# @example oku
#? Kontrol dosyasındaki bilgilerin bir kısmı; bütün çıktı 60 satırdan uzun.
pg_controldata -D /srv/sigorta/data | grep -E "^(Database cluster state|Latest checkpoint's REDO WAL file|Latest checkpoint's TimeLineID|wal_level setting|max_connections setting|Database block size|Bytes per WAL segment|Data page checksum version):"

# @example sql
#? Aynı bilgilerin bir kısmı SQL'den de okunur.
psql -Atc "SELECT 'timeline: ' || timeline_id || ', redo dosyası: ' || redo_wal_file FROM pg_control_checkpoint()"
psql -Atc "SELECT 'WAL segmenti: ' || bytes_per_wal_segment / 1048576 || ' MB, checksum sürümü: ' || data_page_checksum_version FROM pg_control_init()"

# @example durum
#? Temiz kapanış ile çökme kontrol dosyasında farklı görünür.
pg_ctl -D /srv/sigorta/data -m fast -w stop > /dev/null
pg_controldata /srv/sigorta/data | grep "Database cluster state"
pg_ctl -D /srv/sigorta/data -l /srv/sigorta/sunucu.log -w start > /dev/null
pg_ctl -D /srv/sigorta/data -m immediate -w stop > /dev/null
pg_controldata /srv/sigorta/data | grep "Database cluster state"

# @example resetwal-calisan
#? pg_resetwal çalışan bir sunucuda kullanılmaz; kilit dosyasını görünce reddeder.
pg_ctl -D /srv/sigorta/data -l /srv/sigorta/sunucu.log -w start > /dev/null
pg_resetwal -D /srv/sigorta/data
echo "çıkış kodu: $?"

# @example resetwal-kirli
#? Temiz kapanmamış bir kümede -f olmadan çalışmaz.
pg_ctl -D /srv/sigorta/data -m immediate -w stop > /dev/null
pg_resetwal -D /srv/sigorta/data
echo "çıkış kodu: $?"

# @example resetwal-kayip
#? Son checkpoint'ten sonra 500 satır daha COMMIT eder, sonra sunucu çöker.
pg_ctl -D /srv/sigorta/data -l /srv/sigorta/sunucu.log -w start > /dev/null
psql -Atc "SELECT count(*) || ' satır, son checkpoint''tan önce' FROM police"
psql -qc "INSERT INTO police SELECT g, 'müşteri ' || g FROM generate_series(1001, 1500) g"
psql -Atc "SELECT count(*) || ' satır, COMMIT edildi' FROM police"
pg_ctl -D /srv/sigorta/data -m immediate -w stop > /dev/null
#? WAL'ı -f ile sıfırlar: kurtarmanın ihtiyaç duyduğu kayıtlar gider.
pg_resetwal -f -D /srv/sigorta/data
pg_ctl -D /srv/sigorta/data -l /srv/sigorta/sunucu.log -w start > /dev/null
psql -Atc "SELECT count(*) || ' satır, pg_resetwal sonrası' FROM police"

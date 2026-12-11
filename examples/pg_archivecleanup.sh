# pg_archivecleanup: removing WAL that is no longer needed from an archive.
# Spor Salonu: a gym chain's standby restores from a staging archive that fills its disk.

# @example kur
#? Arşivleyen bir küme: her WAL dosyası /srv/spor/arsiv'e kopyalanır.
initdb -D /srv/spor/data > /dev/null 2>&1
mkdir /srv/spor/arsiv
cat >> /srv/spor/data/postgresql.conf <<'CONF'
archive_mode = on
archive_command = 'cp %p /srv/spor/arsiv/%f'
CONF
pg_ctl -D /srv/spor/data -l /srv/spor/sunucu.log -w start > /dev/null
#? Birkaç WAL dosyası üretir; arada iki temel yedek alır (WAL'sız: -X none).
psql -qc "CREATE TABLE uye (id int)"
for i in 1 2; do psql -qc "INSERT INTO uye SELECT generate_series(1, 1000)" -c "SELECT pg_switch_wal()" > /dev/null; done
pg_basebackup -D /srv/spor/yedek1 -X none 2> /dev/null
for i in 1 2 3; do psql -qc "INSERT INTO uye SELECT generate_series(1, 1000)" -c "SELECT pg_switch_wal()" > /dev/null; done
pg_basebackup -D /srv/spor/yedek2 -X none 2> /dev/null
psql -qc "SELECT pg_switch_wal()" > /dev/null
sleep 2
ls /srv/spor/arsiv

# @example dry-run
#? -n: hiçbir şey silmeden, silinecek dosyaların adlarını yazar.
pg_archivecleanup -n /srv/spor/arsiv 000000010000000000000004 | sed 's|/srv/spor/arsiv/||'

# @example backup
#? Bir .backup dosyasının adı verilirse yalnızca öneki kullanılır: o yedekten önceki her şey silinir.
pg_archivecleanup /srv/spor/arsiv $(cd /srv/spor/arsiv && ls *.backup | tail -1)
ls /srv/spor/arsiv

# @example eski-yedek
#? Arşiv uzun süreli bir arşivdi ve eski yedek hâlâ ona güveniyordu: ilk yedeğin WAL'ı gitti.
pg_verifybackup -w /srv/spor/arsiv /srv/spor/yedek1 2>&1 | sed 's|/srv/spor/||g' | head -3
echo "çıkış kodu: ${PIPESTATUS[0]}"
#? İkinci yedek hâlâ doğrulanıyor.
pg_verifybackup -q -w /srv/spor/arsiv /srv/spor/yedek2
echo "çıkış kodu: $?"

# @example b
#? -b: yedek geçmişi (.backup) dosyalarını da siler.
pg_archivecleanup -b /srv/spor/arsiv 000000010000000000000007
ls /srv/spor/arsiv

# 19.2 File Locations, with 19.1.5 include / include_if_exists / include_dir.
# Eczane: a pharmacy chain keeps one config layout on every server.

# @example kur
#? Deneme kümesi.
initdb -D /srv/eczane/data > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/eczane/data/postgresql.conf
pg_ctl -D /srv/eczane/data -l /srv/eczane/sunucu.log -w start > /dev/null

# @example konumlar
#? Varsayılan kurulumda bütün ayar dosyaları veri dizininde.
psql -Atc "SELECT name || ' = ' || setting || '  (' || context || ')' FROM pg_settings WHERE category = 'File Locations' ORDER BY name"

# @example ayri-dizin
#? Ayar dosyalarını veri dizininin dışına, /srv/eczane/conf'a taşır.
pg_ctl -D /srv/eczane/data -w stop > /dev/null
mkdir /srv/eczane/conf
mv /srv/eczane/data/postgresql.conf /srv/eczane/data/pg_hba.conf /srv/eczane/data/pg_ident.conf /srv/eczane/data/pg_hosts.conf /srv/eczane/conf/
#? Asıl veri dizinini postgresql.conf'a yazar; -D artık ayar dizinini gösterir.
echo "data_directory = '/srv/eczane/data'" >> /srv/eczane/conf/postgresql.conf
pg_ctl -D /srv/eczane/conf -l /srv/eczane/sunucu.log -w start > /dev/null
psql -Atc "SELECT name || ' = ' || setting FROM pg_settings WHERE name IN ('config_file', 'data_directory', 'hba_file') ORDER BY name"

# @example include-dir
#? conf.d dizini: üç dosya, gizli bir dosya ve .conf ile bitmeyen bir not.
mkdir /srv/eczane/conf/conf.d
echo "work_mem = '8MB'"        > /srv/eczane/conf/conf.d/00ortak.conf
echo "work_mem = '32MB'"       > /srv/eczane/conf/conf.d/01bellek.conf
echo "work_mem = '64MB'"       > /srv/eczane/conf/conf.d/02sunucu.conf
echo "work_mem = '1GB'"        > /srv/eczane/conf/conf.d/.eski.conf
echo "work_mem = '2GB'"        > /srv/eczane/conf/conf.d/notlar.txt
#? postgresql.conf'un sonuna ekler; göreli yol postgresql.conf'un dizinine göre.
echo "include_dir 'conf.d'" >> /srv/eczane/conf/postgresql.conf
psql -qAtc "SELECT pg_reload_conf()" > /dev/null
sleep 1
psql -Atc "SELECT replace(sourcefile, '/srv/eczane/conf/', '') || ' | ' || setting || ' | ' || applied FROM pg_file_settings WHERE name = 'work_mem' ORDER BY seqno"
psql -Atc "SHOW work_mem"

# @example include-yok
#? Olmayan bir dosyayı include ile ekler ve yeniden yükletir.
echo "work_mem = '128MB'" >> /srv/eczane/conf/postgresql.conf
echo "include 'sube.conf'" >> /srv/eczane/conf/postgresql.conf
psql -qAtc "SELECT pg_reload_conf()" > /dev/null
sleep 1
grep -E 'sube.conf|not applied|no changes' /srv/eczane/sunucu.log | tail -2
psql -Atc "SHOW work_mem"

# @example include-if-exists
#? Aynı satır include_if_exists ile: dosya yoksa yalnızca log'a yazılır, okuma sürer.
sed -i "s/^include 'sube.conf'/include_if_exists 'sube.conf'/" /srv/eczane/conf/postgresql.conf
psql -qAtc "SELECT pg_reload_conf()" > /dev/null
sleep 1
grep -E 'sube.conf' /srv/eczane/sunucu.log | tail -1
psql -Atc "SHOW work_mem"

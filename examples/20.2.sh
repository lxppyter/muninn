# 20.2 User Name Maps: operating-system users mapped to database roles with
# pg_ident.conf, peer authentication on the local socket.

# @example kur
initdb -D /srv/vet/data --auth-local=peer > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/vet/data/postgresql.conf
cat > /srv/vet/data/pg_hba.conf <<'HBA'
# TYPE  DATABASE  USER      METHOD
local   all       postgres  peer
local   all       all       peer map=klinik
HBA
cat > /srv/vet/data/pg_ident.conf <<'IDENT'
# MAP   SYSTEM-USER  PG-USER
klinik  deploy       uygulama
klinik  ahmet        ahmet
klinik  ahmet        rapor
IDENT
pg_ctl -D /srv/vet/data -l /srv/vet/sunucu.log start > /dev/null
psql -q -c "CREATE ROLE uygulama LOGIN" -c "CREATE ROLE rapor LOGIN" -c "CREATE ROLE ahmet LOGIN" -c "CREATE ROLE ayse LOGIN"
psql -c "SELECT line_number AS satir, map_name, sys_name, pg_username FROM pg_ident_file_mappings ORDER BY line_number"

# @example deploy
sudo -u deploy psql -d postgres -U uygulama -Atc "SELECT 'işletim sistemi: deploy → rol: ' || current_user"

# @example deploy-rapor error
sudo -u deploy psql -d postgres -U rapor -c "SELECT 1"

# @example log
grep -oE "(FATAL|DETAIL|LOG):.*" /srv/vet/sunucu.log | grep -vE "database system|listening|starting|ready" | tail -n 3

# @example ahmet
sudo -u ahmet psql -d postgres -U ahmet -Atc "SELECT current_user"
sudo -u ahmet psql -d postgres -U rapor -Atc "SELECT current_user"

# @example ayse error
sudo -u ayse psql -d postgres -U ayse -c "SELECT 1"

# @example regex
echo 'klinik  /^(.*)$     \1' >> /srv/vet/data/pg_ident.conf
psql -Atc "SELECT pg_reload_conf()"
sleep 1
sudo -u ayse psql -d postgres -U ayse -Atc "SELECT current_user"

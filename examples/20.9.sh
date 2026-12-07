# 20.9 Peer Authentication: the operating-system user on the local socket
# becomes the database identity, with no password.

# @example kur
initdb -D /srv/kargo/data --auth-local=peer > /dev/null 2>&1
echo "log_line_prefix = ''" >> /srv/kargo/data/postgresql.conf
cat > /srv/kargo/data/pg_hba.conf <<'HBA'
# TYPE  DATABASE  USER  METHOD
local   all       all   peer
HBA
pg_ctl -D /srv/kargo/data -l /srv/kargo/sunucu.log start > /dev/null
psql -q -c "CREATE ROLE deploy LOGIN" -c "CREATE ROLE ahmet LOGIN"
psql -c "SELECT line_number AS satir, type, database, user_name, auth_method FROM pg_hba_file_rules"

# @example deploy
sudo -u deploy psql -d postgres -Atc "SELECT current_user, system_user"

# @example ahmet-deploy error
sudo -u ahmet psql -d postgres -U deploy -c "SELECT 1"

# @example ayse error
sudo -u ayse psql -d postgres -c "SELECT 1"

# @example log
grep -oE "(FATAL|DETAIL|LOG):.*" /srv/kargo/sunucu.log | grep -vE "database system|listening|starting|ready" | tail -n 4

# @example tcp error
sudo -u deploy psql -h 127.0.0.1 -d postgres -c "SELECT 1"

# @example host-peer
cat >> /srv/kargo/data/pg_hba.conf <<'HBA'
host    all       all   127.0.0.1/32  peer
HBA
psql -Atc "SELECT pg_reload_conf()"
sleep 1
psql -c "SELECT line_number AS satir, auth_method, error FROM pg_hba_file_rules WHERE line_number > 2"
grep -oE "(LOG|CONTEXT):.*" /srv/kargo/sunucu.log | grep -E "peer|not reloaded|line 3" | tail -n 3

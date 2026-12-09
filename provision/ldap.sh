#!/usr/bin/env bash
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive

# Configurar cliente DNS para usar dns.joaquin.test (192.168.57.5)
if ! grep -q "192.168.57.5" /etc/dhcp/dhclient.conf 2>/dev/null; then
  echo 'prepend domain-name-servers 192.168.57.5;' >> /etc/dhcp/dhclient.conf
  echo 'prepend domain-search "joaquin.test";' >> /etc/dhcp/dhclient.conf
fi

cat <<'EOF' > /etc/resolv.conf
search joaquin.test
nameserver 192.168.57.5
EOF

# Preconfigurar slapd de forma desatendida
debconf-set-selections <<'EOF'
slapd slapd/internal/generated_adminpw password ldap
slapd slapd/internal/adminpw password ldap
slapd slapd/password2 password ldap
slapd slapd/password1 password ldap
slapd slapd/dump_database_destdir string /var/backups/slapd-VERSION
slapd slapd/domain string joaquin.test
slapd shared/organization string Empresa S.A.
slapd slapd/backend string MDB
slapd slapd/purge_database boolean false
slapd slapd/move_old_database boolean true
slapd slapd/no_configuration boolean false
EOF

apt-get update
apt-get install -y slapd ldap-utils

systemctl enable slapd
systemctl restart slapd

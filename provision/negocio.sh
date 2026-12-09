#!/usr/bin/env bash
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive

apt-get update
apt-get install -y apache2 curl ldap-utils

# Configurar cliente DNS para usar dns.joaquin.test (192.168.57.5)
if ! grep -q "192.168.57.5" /etc/dhcp/dhclient.conf 2>/dev/null; then
  echo 'prepend domain-name-servers 192.168.57.5;' >> /etc/dhcp/dhclient.conf
  echo 'prepend domain-search "joaquin.test";' >> /etc/dhcp/dhclient.conf
fi

cat <<'EOF' > /etc/resolv.conf
search joaquin.test
nameserver 192.168.57.5
EOF

# Crear recurso protegido
install -d /var/www/html/privado
echo 'Acceso validado mediante LDAP.' > /var/www/html/privado/index.html

# Habilitar módulos LDAP de Apache
a2enmod ldap authnz_ldap
systemctl enable apache2
systemctl restart apache2

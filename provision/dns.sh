#!/usr/bin/env bash
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive

apt-get update
apt-get install -y bind9 bind9utils dnsutils

cat <<'EOF' > /etc/bind/named.conf.options
options {
    directory "/var/cache/bind";

    forwarders {
        8.8.8.8;
        1.1.1.1;
    };

    listen-on { any; };
    allow-query { any; };
    allow-recursion { any; };
    recursion yes;

    dnssec-validation no;
};
EOF

cat <<'EOF' > /etc/bind/named.conf.local
zone "joaquin.test" {
    type master;
    file "/etc/bind/db.joaquin.test";
};

zone "57.168.192.in-addr.arpa" {
    type master;
    file "/etc/bind/db.192.168.57";
};
EOF

cat <<'EOF' > /etc/bind/db.joaquin.test
$TTL    604800
@       IN      SOA     dns.joaquin.test. admin.joaquin.test. (
                              2         ; Serial
                         604800         ; Refresh
                          86400         ; Retry
                        2419200         ; Expire
                         604800 )       ; Negative Cache TTL
;
@       IN      NS      dns.joaquin.test.
dns     IN      A       192.168.57.5
negocio IN      A       192.168.57.7
ldap    IN      A       192.168.57.8
EOF

cat <<'EOF' > /etc/bind/db.192.168.57
$TTL    604800
@       IN      SOA     dns.joaquin.test. admin.joaquin.test. (
                              2         ; Serial
                         604800         ; Refresh
                          86400         ; Retry
                        2419200         ; Expire
                         604800 )       ; Negative Cache TTL
;
@       IN      NS      dns.joaquin.test.
5       IN      PTR     dns.joaquin.test.
7       IN      PTR     negocio.joaquin.test.
8       IN      PTR     ldap.joaquin.test.
EOF

named-checkconf
named-checkzone joaquin.test /etc/bind/db.joaquin.test
named-checkzone 57.168.192.in-addr.arpa /etc/bind/db.192.168.57

systemctl restart named
systemctl enable named

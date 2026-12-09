# Informe de Pruebas y Evidencias (Logs)

## 1. Verificación del árbol base de OpenLDAP

Comando ejecutado en `ldap`:
```bash
sudo ldapsearch -Q -LLL -Y EXTERNAL -H ldapi:/// -b "dc=joaquin,dc=test"
```
Salida:
```ldif
dn: dc=joaquin,dc=test
objectClass: top
objectClass: dcObject
objectClass: organization
o: Empresa S.A.
dc: joaquin
```

---

## 2. Autenticación del usuario de prueba (`ldapwhoami`)

### Credenciales válidas (`jdoe`)
```bash
ldapwhoami -x -D "uid=jdoe,ou=Usuarios,dc=joaquin,dc=test" -W
```
Salida:
```text
dn:uid=jdoe,ou=Usuarios,dc=joaquin,dc=test
```

### Credenciales incorrectas (`jdoe`)
```bash
ldapwhoami -x -D "uid=jdoe,ou=Usuarios,dc=joaquin,dc=test" -W
```
Salida:
```text
ldap_bind: Invalid credentials (49)
```

---

## 3. Consulta `ldapsearch` sobre el árbol completo (`dc=joaquin,dc=test`)

```bash
ldapsearch -x -D "cn=admin,dc=joaquin,dc=test" -W -b "dc=joaquin,dc=test"
```
Salida:
```ldif
# extended LDIF
#
# LDAPv3
# base <dc=joaquin,dc=test> with scope subtree
# filter: (objectclass=*)
# requesting: ALL
#

# joaquin.test
dn: dc=joaquin,dc=test
objectClass: top
objectClass: dcObject
objectClass: organization
o: Empresa S.A.
dc: joaquin

# Usuarios, joaquin.test
dn: ou=Usuarios,dc=joaquin,dc=test
objectClass: organizationalUnit
ou: Usuarios

# Grupos, joaquin.test
dn: ou=Grupos,dc=joaquin,dc=test
objectClass: organizationalUnit
ou: Grupos

# webusers, Grupos, joaquin.test
dn: cn=webusers,ou=Grupos,dc=joaquin,dc=test
objectClass: posixGroup
cn: webusers
gidNumber: 2000
memberUid: jdoe

# jdoe, Usuarios, joaquin.test
dn: uid=jdoe,ou=Usuarios,dc=joaquin,dc=test
objectClass: inetOrgPerson
objectClass: posixAccount
objectClass: shadowAccount
cn: John Doe
sn: Doe
uid: jdoe
uidNumber: 1001
gidNumber: 2000
homeDirectory: /home/jdoe
loginShell: /bin/bash
mail: jdoe@joaquin.test
userPassword:: e1NTSEF9Q2pjeUc0MEQrZzFxUXhyR1RiM054cUJxMHYzb1l5V2c=

# ldap-reader, joaquin.test
dn: cn=ldap-reader,dc=joaquin,dc=test
objectClass: organizationalRole
objectClass: simpleSecurityObject
cn: ldap-reader
description: Cuenta de consulta LDAP para Apache
userPassword:: e1NTSEF9VE5KbHFBbXpTKzVVQ214RDJVWTZIWnlxZ2FoUDRrNk4=

# search result
search: 2
result: 0 Success

# numResponses: 7
# numEntries: 6
```

---

## 4. Pruebas de acceso HTTP a `/privado/` en Apache

### Acceso autorizado (`jdoe` con contraseña válida)
```bash
curl -i -u jdoe http://192.168.57.7/privado/
```
Salida:
```http
HTTP/1.1 200 OK
Date: Wed, 09 Dec 2026 11:46:45 GMT
Server: Apache/2.4.71 (Debian)
Last-Modified: Wed, 09 Dec 2026 11:42:04 GMT
ETag: "1f-66231f2a6796f"
Accept-Ranges: bytes
Content-Length: 31
Content-Type: text/html

Acceso validado mediante LDAP.
```

### Acceso no autorizado (contraseña incorrecta)
```bash
curl -i -u jdoe http://192.168.57.7/privado/
```
Salida:
```http
HTTP/1.1 401 Unauthorized
Date: Wed, 09 Dec 2026 11:46:45 GMT
Server: Apache/2.4.71 (Debian)
WWW-Authenticate: Basic realm="Acceso LDAP"
Content-Length: 499
Content-Type: text/html; charset=iso-8859-1

<!DOCTYPE HTML PUBLIC "-//W3C//DTD HTML 4.01//EN" "http://www.w3.org/TR/html4/strict.dtd">
<html><head>
<title>401 Unauthorized</title>
</head><body>
<h1>Unauthorized</h1>
<p>This server could not verify that you
are authorized to access the document
requested.  Either you supplied the wrong
credentials (e.g., bad password), or your
browser doesn't understand how to supply
the credentials required.</p>
<hr>
<address>Apache/2.4.71 (Debian) Server at 192.168.57.7 Port 80</address>
</body></html>
```

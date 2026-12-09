# Práctica: Configuración de un servidor LDAP paso a paso

## 1. Arquitectura e Infraestructura (Vagrant)

La práctica despliega tres máquinas virtuales basadas en `debian/bookworm64` sobre una red privada (`192.168.57.0/24`) definida en [`Vagrantfile`](Vagrantfile):

| Elemento | Nombre DNS | Dirección IP | Rol |
| :--- | :--- | :--- | :--- |
| Dominio Base | `joaquin.test` | - | Dominio común de la infraestructura |
| Servidor DNS | `dns.joaquin.test` | `192.168.57.5/24` | BIND9 con zona directa e inversa para `joaquin.test` |
| Servidor de negocio | `negocio.joaquin.test` | `192.168.57.7/24` | Apache2 con recurso protegido `/privado` |
| Servidor LDAP | `ldap.joaquin.test` | `192.168.57.8/24` | OpenLDAP (`slapd`) con base `dc=joaquin,dc=test` |

---

## 2. Estructura del Árbol de Directorio (DIT)

El directorio OpenLDAP tiene como raíz `dc=joaquin,dc=test` (organización `Empresa S.A.`) y se ha estructurado mediante ficheros LDIF en `files/ldif/`:

1. [`files/ldif/unidades_organizativas.ldif`](files/ldif/unidades_organizativas.ldif):
   - `ou=Usuarios,dc=joaquin,dc=test`
   - `ou=Grupos,dc=joaquin,dc=test`
2. [`files/ldif/grupos.ldif`](files/ldif/grupos.ldif):
   - Grupo POSIX `cn=webusers,ou=Grupos,dc=joaquin,dc=test` (`gidNumber: 2000`, miembro `memberUid: jdoe`).
3. [`files/ldif/usuarios.ldif`](files/ldif/usuarios.ldif):
   - Usuario `uid=jdoe,ou=Usuarios,dc=joaquin,dc=test` con clases `inetOrgPerson`, `posixAccount` y `shadowAccount`, correo `jdoe@joaquin.test` y contraseña cifrada con `{SSHA}` mediante `slappasswd`.
4. [`files/ldif/ldap-reader.ldif`](files/ldif/ldap-reader.ldif):
   - Cuenta de servicio de solo lectura `cn=ldap-reader,dc=joaquin,dc=test` (`organizationalRole` + `simpleSecurityObject`) con contraseña cifrada en `{SSHA}`.

---

## 3. Configuración de Apache con LDAP

En la máquina `negocio` (`192.168.57.7`) se habilitan los módulos `ldap` y `authnz_ldap` (`sudo a2enmod ldap authnz_ldap`) y se protege la ruta `/privado` en `/etc/apache2/conf-available/ldap-auth.conf` (con permisos `600` y **sin subirlo al repositorio Git** para no exponer la contraseña de la cuenta de consulta):

```apache
<Location "/privado">
  AuthType Basic
  AuthName "Acceso LDAP"
  AuthBasicProvider ldap
  AuthLDAPURL "ldap://ldap.joaquin.test:389/ou=Usuarios,dc=joaquin,dc=test?uid?sub?(objectClass=inetOrgPerson)"
  AuthLDAPBindDN "cn=ldap-reader,dc=joaquin,dc=test"
  AuthLDAPBindPassword "<CONTRASENA_LDAP_READER>"
  AuthLDAPGroupAttribute memberUid
  AuthLDAPGroupAttributeIsDN off
  Require ldap-group cn=webusers,ou=Grupos,dc=joaquin,dc=test
</Location>
```

### Explicación de los parámetros clave

- **URL LDAP (`AuthLDAPURL`)**:
  `ldap://ldap.joaquin.test:389/ou=Usuarios,dc=joaquin,dc=test?uid?sub?(objectClass=inetOrgPerson)`
  - `ldap://ldap.joaquin.test:389`: servidor LDAP resuelto a través del DNS interno `192.168.57.5` por el puerto estándar `389`.
  - `ou=Usuarios,dc=joaquin,dc=test`: base de búsqueda (*Base DN*) donde residen los usuarios.
  - `uid`: atributo utilizado para identificar el nombre de usuario introducido en el login HTTP Basic.
  - `sub`: alcance de búsqueda (*scope subtree*), busca en la OU indicada y cualquier subnivel.
  - `(objectClass=inetOrgPerson)`: filtro LDAP que restringe la búsqueda a entradas de usuario válidas.
- **Cuenta de consulta (`AuthLDAPBindDN` y `AuthLDAPBindPassword`)**:
  Apache se autentica primero como `cn=ldap-reader,dc=joaquin,dc=test` usando su contraseña almacenada fuera de Git para buscar el DN completo del usuario que intenta iniciar sesión (evitando usar la cuenta administradora `cn=admin`). Una vez encontrado el DN (por ejemplo, `uid=jdoe,ou=Usuarios,dc=joaquin,dc=test`), Apache realiza un *bind* LDAP con dicho DN y la contraseña proporcionada por el cliente web.
- **Autorización por grupo (`AuthLDAPGroupAttribute`, `AuthLDAPGroupAttributeIsDN`, `Require ldap-group`)**:
  - `AuthLDAPGroupAttribute memberUid` indica que la pertenencia al grupo se comprueba mediante el atributo `memberUid`.
  - `AuthLDAPGroupAttributeIsDN off` especifica que `memberUid` almacena el identificador corto del usuario (`jdoe`) en lugar del DN completo.
  - `Require ldap-group cn=webusers,ou=Grupos,dc=joaquin,dc=test` limita el acceso a `/privado` únicamente a los miembros del grupo `webusers`.

> **Nota de seguridad:** Esta práctica utiliza HTTP y LDAP sin cifrado TLS deliberadamente para centrarse en la integración de autenticación y autorización. En un entorno de producción se debe usar HTTPS y LDAPS/StartTLS, además de ACLs restrictivas de mínimo privilegio en OpenLDAP.

---

## 4. Informe de Pruebas y Evidencias (Logs)

### 4.1. Verificación del árbol base de OpenLDAP

```bash
sudo ldapsearch -Q -LLL -Y EXTERNAL -H ldapi:/// -b "dc=joaquin,dc=test"
```

```ldif
dn: dc=joaquin,dc=test
objectClass: top
objectClass: dcObject
objectClass: organization
o: Empresa S.A.
dc: joaquin
```

![Verificación de estructura base en OpenLDAP](capturas/01_estructura_base_ldapsearch.png)

### 4.2. Carga de ficheros LDIF y generación de contraseñas

![Carga de ficheros LDIF y hash con slappasswd](capturas/02_carga_ldif_y_slappasswd.png)

### 4.3. Autenticación del usuario de prueba (`ldapwhoami`) y cuenta `ldap-reader`

**Credenciales válidas (`jdoe`):**
```bash
ldapwhoami -x -D "uid=jdoe,ou=Usuarios,dc=joaquin,dc=test" -W
```
```text
dn:uid=jdoe,ou=Usuarios,dc=joaquin,dc=test
```

**Credenciales incorrectas (`jdoe`):**
```bash
ldapwhoami -x -D "uid=jdoe,ou=Usuarios,dc=joaquin,dc=test" -W
```
```text
ldap_bind: Invalid credentials (49)
```

![Comprobación con ldapwhoami y ldap-reader](capturas/03_ldapwhoami_y_reader.png)

### 4.4. Consulta `ldapsearch` sobre el árbol completo (`dc=joaquin,dc=test`)

```bash
ldapsearch -x -D "cn=admin,dc=joaquin,dc=test" -W -b "dc=joaquin,dc=test"
```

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

![Consulta ldapsearch sobre el árbol completo](capturas/04_ldapsearch_arbol_completo.png)

### 4.5. Pruebas de acceso HTTP a `/privado/` en Apache

**Acceso autorizado (`jdoe` con contraseña válida):**
```bash
curl -i -u jdoe http://192.168.57.7/privado/
```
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

**Acceso no autorizado (contraseña incorrecta):**
```bash
curl -i -u jdoe http://192.168.57.7/privado/
```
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

![Pruebas de acceso HTTP a /privado/ con curl](capturas/05_apache_curl_privado.png)
![Pruebas de acceso HTTP a /privado/ con jdoe](capturas/acceso-valido-jdoe.png)


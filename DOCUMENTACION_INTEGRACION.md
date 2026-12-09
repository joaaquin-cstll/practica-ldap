# Documentación de Integración: Apache + OpenLDAP + DNS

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

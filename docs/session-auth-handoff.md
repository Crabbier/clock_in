# Persistencia segura de sesiones web: guia de implementacion

## Objetivo y alcance

Que los portales web de administrador, empleado y developer conserven una
sesion valida al recargar la pagina, sin exponer el secreto de sesion a
`localStorage`, `sessionStorage` ni JavaScript. Conservar la revocacion, la
separacion de roles y la caducidad que ya implementa la API. El kiosco y su
PIN no forman parte de esta migracion. Este documento es una guia para la
siguiente fase; **la implementacion aun no se ha hecho**.

## Estado actual comprobado

- `api/src/admin.php`, `api/src/employee.php` y `api/src/developer.php`
  crean tokens opacos con `random_bytes(32)`, almacenan su hash SHA-256 en
  `admin_sessions`, `employee_sessions` y `developer_sessions`, y aceptan
  `Authorization: Bearer`. El vencimiento absoluto es de ocho horas;
  logout revoca la fila. `last_used_at_utc` se actualiza, pero actualmente
  **no** aplica un tiempo de inactividad.
- `lib/data/admin_api.dart`, `lib/data/employee_api.dart` y
  `lib/data/developer_api.dart` guardan el token en el campo `_token` de
  cada instancia. `lib/app.dart` crea clientes nuevos; una recarga pierde
  los tokens. Los tres clientes tienen `currentUser()` pero las pantallas
  no restauran la sesion al arrancar.
- `lib/features/admin/admin_screen.dart`,
  `lib/features/employee/employee_portal_screen.dart` y
  `lib/features/developer/developer_screen.dart` muestran el login cuando
  `_user == null`. Actualmente no distinguen "comprobando sesion" de
  "no autenticado".
- `api/src/bootstrap.php::configure_cors()` permite un solo origen
  configurado y no emite `Access-Control-Allow-Credentials`. `api/public/index.php`
  despacha los portales y envia `Cache-Control: no-store`. El despliegue
  documentado en `README.md` permite servir portales y API bajo rutas
  distintas del mismo origen HTTPS.
- `lib/data/api_retry.dart` reintenta GET por defecto, no POST; conservar
  esta precaucion para login/logout y operaciones de escritura.
- `README.md` describe expresamente que admin y empleado pierden la
  autenticacion al recargar; actualizarlo al cambiar el comportamiento.

## Decision tecnica recomendada

Usar las **sesiones opacas revocables existentes** y transportar el secreto
en cookies de sesion emitidas por la API con `HttpOnly`, `Secure` y `SameSite`
apropiado. En cada arranque web, consultar `/auth/me` antes de decidir si
se muestra el login. No introducir JWT ni almacenar bearer tokens en
`localStorage`: JWT no resuelve la persistencia por si mismo y complica la
revocacion; el almacenamiento legible por JS aumenta el impacto de XSS.

Preferir portales y API en el **mismo origen HTTPS**. Confirmar la topologia
real de despliegue antes de fijar nombres, `Path` y `SameSite` de cookies:
la API puede estar en `/api/v1/` o en otra ruta, como `/api/public/`.
Usar cookies independientes por portal, con nombres distintos y ruta de
API lo mas acotada posible, sin `Domain` compartido innecesariamente.
`__Host-` exige `Path=/`; no combinar ese prefijo con un `Path` restringido.
Si algun portal usa otro origen, habilitar credenciales en el transporte
web y CORS con origen explicito (nunca `*`), `Vary: Origin` y los encabezados
necesarios para CSRF. Si se usan sitios distintos (no solo origenes
distintos), revisar restricciones de cookies de terceros y valorar servir
la API a traves del mismo sitio antes de elegir `SameSite=None`.

Si las compilaciones nativas usan estos clientes, preservar un transporte
Bearer para ellas mediante una separacion de plataforma explicita; no
depender de cookies del navegador en nativo. Evitar dos mecanismos activos
simultaneamente en una misma solicitud web sin una regla clara para elegir
la identidad.

## Contrato de seguridad y cambios por etapas

1. **API y sesiones.** Reutilizar la busqueda del hash, las tablas, las
   restricciones de cuenta/rol y la revocacion existentes. Tras login
   exitoso, emitir cookie segura con el secreto opaco y vencimiento
   coherente con la fila en DB. No incluir el token en el JSON de respuesta
   web. En logout, revocar en DB y borrar la cookie con los mismos atributos
   `Path`/nombre. `/auth/me` debe comprobar vigencia y devolver el usuario
   actual; nunca confiar en un usuario guardado por el cliente. Definir
   explicitamente precedencia y compatibilidad temporal si se mantienen
   Bearer y cookie durante el despliegue. Evitar filtrar secretos en URL,
   logs y mensajes de error.
2. **CSRF.** Una cookie se envia automaticamente, por lo que toda operacion
   autenticada que modifica estado (POST, PATCH, PUT y futuras DELETE)
   debe validar un token CSRF por sesion enviado en un encabezado
   personalizado. Una opcion acorde con las sesiones de DB es guardar
   el hash de un token CSRF aleatorio en la fila de sesion, devolver el
   token CSRF (no el secreto de sesion) en login y `/auth/me`, y compararlo
   de forma segura en el servidor. Incluir migraciones para bases ya
   instaladas y actualizar `api/database/schema.sql`; definir como se
   valida durante una migracion con sesiones existentes. Proteger login
   frente a login CSRF mediante comprobacion de `Origin`/`Referer` segun
   el despliegue y politica para peticiones sin esos encabezados. Rechazar
   origenes inesperados en mutaciones; CORS por si solo no impide CSRF,
   y `SameSite` no reemplaza el control CSRF (incluidos subdominios del
   mismo sitio). Mantener las rutas publicas, invitaciones y el kiosco
   funcionales con su proteccion pertinente.
3. **Cliente web.** Configurar el cliente HTTP web para enviar y aceptar
   cookies tanto en login como en `/auth/me` y demas solicitudes. No leer
   el secreto desde Dart. Enviar el encabezado CSRF recibido en login o
   `/auth/me` para mutaciones; mantenerlo solo en memoria y reobtenerlo
   al recargar. Manejar 401 limpiando estado autenticado; no tratar fallas
   de red como credenciales invalidas ni cerrar una sesion valida por un
   error transitorio. Mostrar el error y permitir reintentar la
   comprobacion. Mantener el requisito de HTTPS salvo desarrollo local.
4. **Pantallas.** Incorporar estados `comprobando`, `autenticado` y
   `no autenticado` al inicio de cada portal. Consultar `/auth/me` una
   sola vez al inicializar; tras exito, obtener los datos de la pantalla
   igual que despues del login. Evitar mostrar un instante el formulario
   de acceso o datos de otra cuenta durante la restauracion. Respetar
   `must_change_password` del empleado y revocacion/logout. Si una
   solicitud autenticada posterior devuelve 401, volver a login de
   manera consistente, no dejar una pantalla con `_user` antiguo.
5. **Despliegue.** Comprobar HTTPS extremo a extremo y atributos de
   `Set-Cookie`/eliminacion en el navegador; documentar el origen y
   ruta reales. No activar una politica CORS de credenciales para
   origenes arbitrarios. Si se desea "recordarme" mas de ocho horas,
   discutir antes una politica separada de caducidad absoluta, inactividad,
   revocacion y reautenticacion: **no es parte de este objetivo**.

## Pruebas y criterios de aceptacion

- Admin, empleado y developer: login, recarga (incluida pestaña nueva del
  mismo navegador), `/auth/me` y carga de datos sin pedir nuevamente la
  contraseña mientras la sesion sea valida.
- Logout revoca la sesion y elimina la cookie: recargar o usar otra pestaña
  no la recupera. Sesiones vencidas, revocadas, cuentas desactivadas y
  contraseñas de empleado restablecidas no se restauran.
- Un origen no autorizado y una mutacion sin CSRF valido reciben error sin
  modificar datos. Mutacion valida funciona; GET de restauracion no exige
  CSRF. El login no permite que otro origen fije la sesion de la victima.
- Falla de red al arrancar: mostrar error/reintento, no concluir que la
  sesion vencio. 401 autentico: volver a login, sin datos privados antiguos.
  Empleado obligado a cambiar contraseña sigue limitado tras recarga.
- Verificar aislamiento admin/empleado/developer, dominio/ruta de cookies,
  CORS en despliegue real, HTTPS y compatibilidad nativa (si procede).
  Ampliar tests existentes en `test/admin_api_test.dart`,
  `test/employee_api_test.dart`, `test/developer_api_test.dart` y
  `test/widget_test.dart`; añadir tests PHP del contrato de cookie,
  autenticacion, revocacion y CSRF, junto con pruebas de navegador reales
  para cookies HttpOnly y recarga.

Referencias: [OWASP Session Management Cheat Sheet](https://cheatsheetseries.owasp.org/cheatsheets/Session_Management_Cheat_Sheet.html)
y [OWASP CSRF Prevention Cheat Sheet](https://cheatsheetseries.owasp.org/cheatsheets/Cross-Site_Request_Forgery_Prevention_Cheat_Sheet.html).

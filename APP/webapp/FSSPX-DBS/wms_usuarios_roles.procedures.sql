-- ============================================================
-- MODULO: Usuarios, Roles y Permisos por Pantalla - Procedures
-- Requiere que wms_usuarios_roles.tables.sql ya se haya corrido (catalogos + columnas nuevas en
-- `users`), y que wms_horarios_misa.tables.sql ya exista (wms_prioratos).
--
-- Reutiliza wms_prioratos_listar (ya existe en wms_horarios_misa_catalogos.procedures.sql) para
-- listar los prioratos de un distrito -- no se duplica aqui.
-- ============================================================

DROP PROCEDURE IF EXISTS wms_priorato_insertar;
DROP PROCEDURE IF EXISTS wms_priorato_actualizar;
DROP PROCEDURE IF EXISTS wms_catalogo_roles_listar;
DROP PROCEDURE IF EXISTS wms_catalogo_pantallas_listar;
DROP PROCEDURE IF EXISTS wms_usuario_sesion_detalle;
DROP PROCEDURE IF EXISTS wms_usuarios_listar_por_business;
DROP PROCEDURE IF EXISTS wms_usuario_detalle;
DROP PROCEDURE IF EXISTS wms_usuario_pantallas_listar_por_usuario;
DROP PROCEDURE IF EXISTS wms_usuario_insertar;
DROP PROCEDURE IF EXISTS wms_usuario_actualizar;
DROP PROCEDURE IF EXISTS wms_usuario_actualizar_estatus;
DROP PROCEDURE IF EXISTS wms_usuario_pantallas_eliminar_por_usuario;
DROP PROCEDURE IF EXISTS wms_usuario_pantalla_asignar;
DROP PROCEDURE IF EXISTS wms_usuario_eliminar;
DROP PROCEDURE IF EXISTS wms_usuario_pantallas_listar_claves_por_usuario;
DROP PROCEDURE IF EXISTS wms_capilla_resolver_alcance;

DELIMITER $$

-- --------------------------------------------------------
-- Procedure: wms_priorato_insertar
-- Da de alta un priorato nuevo dentro de un distrito -- antes esto se hacia a mano por SQL, ahora
-- lo dispara el boton "Nuevo Priorato" del modulo "Usuarios" (solo lo ve maestra_distrito).
-- --------------------------------------------------------
CREATE PROCEDURE wms_priorato_insertar (
  IN p_fk_distrito     INT UNSIGNED,
  IN p_priorato_nombre VARCHAR(150)
)
BEGIN
  INSERT INTO wms_prioratos (fk_distrito, priorato_nombre)
  VALUES (p_fk_distrito, p_priorato_nombre);

  SELECT id_priorato, fk_distrito, priorato_nombre, status, fecha_registro
  FROM wms_prioratos
  WHERE id_priorato = LAST_INSERT_ID();
END$$


-- --------------------------------------------------------
-- Procedure: wms_priorato_actualizar
-- Edita el nombre de un priorato ya existente -- botón de lápiz del panel izquierdo de "Usuarios".
-- --------------------------------------------------------
CREATE PROCEDURE wms_priorato_actualizar (
  IN p_id_priorato     INT UNSIGNED,
  IN p_priorato_nombre VARCHAR(150)
)
BEGIN
  UPDATE wms_prioratos
  SET priorato_nombre = p_priorato_nombre
  WHERE id_priorato = p_id_priorato;

  SELECT id_priorato, fk_distrito, priorato_nombre, status, fecha_registro
  FROM wms_prioratos
  WHERE id_priorato = p_id_priorato;
END$$


-- --------------------------------------------------------
-- Procedure: wms_catalogo_roles_listar
-- Catalogo fijo de roles, para el <select> "Rol" del formulario "Nuevo Usuario". El controller
-- PHP quita "maestra_distrito" de las opciones (ver Usuarios::valideParms2ListarRolesCatalogo()):
-- esa cuenta solo se crea por fuera, con newaccount.php.
-- --------------------------------------------------------
CREATE PROCEDURE wms_catalogo_roles_listar ()
BEGIN
  SELECT id_rol, rol_clave, rol_nombre, alcance
  FROM wms_catalogo_roles
  WHERE status = 1
  ORDER BY id_rol;
END$$


-- --------------------------------------------------------
-- Procedure: wms_catalogo_pantallas_listar
-- Catalogo de pantallas del Dashboard, para el checklist de permisos del rol "Usuario".
-- --------------------------------------------------------
CREATE PROCEDURE wms_catalogo_pantallas_listar ()
BEGIN
  SELECT id_pantalla, pantalla_clave, pantalla_nombre, pantalla_orden
  FROM wms_catalogo_pantallas
  WHERE status = 1
  ORDER BY pantalla_orden;
END$$


-- --------------------------------------------------------
-- Procedure: wms_usuario_sesion_detalle
-- Resuelve, SIEMPRE fresco desde la DB (nunca desde el JWT), el rol/priorato/business del usuario
-- en sesion -- lo usan tanto main.leftbar.php (para decidir si muestra el menu "Usuarios") como
-- CADA metodo de Usuarios::class.php que requiere ser maestra_distrito (ver
-- Usuarios::requiereMaestraDistrito()). Evitar leerlo del JWT es deliberado: si una maestra le
-- cambia el rol a alguien a medio dia, el cambio aplica de inmediato sin esperar a que esa persona
-- vuelva a iniciar sesion.
-- --------------------------------------------------------
CREATE PROCEDURE wms_usuario_sesion_detalle (
  IN p_pk_user INT
)
BEGIN
  SELECT
    u.pk_user,
    u.fk_business,
    u.fk_rol,
    r.rol_clave,
    r.alcance,
    u.fk_priorato,
    -- fk_business YA ES el id_distrito (ver nota en wms_usuarios_roles.tables.sql) -- no hace
    -- falta ningun JOIN contra `business` para resolverlo.
    u.fk_business AS fk_distrito,
    -- Nombres para mostrar en el header del Dashboard (ver main.leftbar.php).
    d.distrito_pais,
    p.priorato_nombre
  FROM users u
  LEFT JOIN wms_catalogo_roles r ON r.id_rol = u.fk_rol
  LEFT JOIN wms_distritos d ON d.id_distrito = u.fk_business
  LEFT JOIN wms_prioratos p ON p.id_priorato = u.fk_priorato
  WHERE u.pk_user = p_pk_user;
END$$


-- --------------------------------------------------------
-- Procedure: wms_usuarios_listar_por_business
-- Lista TODOS los usuarios de un business (= distrito completo, sin filtrar por priorato) -- solo
-- lo consume la pantalla "Usuarios", que solo ve maestra_distrito.
-- --------------------------------------------------------
CREATE PROCEDURE wms_usuarios_listar_por_business (
  IN p_fk_business INT
)
BEGIN
  SELECT
    u.pk_user,
    u.name,
    u.last_name,
    u.email,
    u.status,
    u.fk_rol,
    r.rol_clave,
    r.rol_nombre,
    u.fk_priorato,
    p.priorato_nombre
  FROM users u
  LEFT JOIN wms_catalogo_roles r ON r.id_rol = u.fk_rol
  LEFT JOIN wms_prioratos p ON p.id_priorato = u.fk_priorato
  WHERE u.fk_business = p_fk_business
  ORDER BY r.id_rol, u.name;
END$$


-- --------------------------------------------------------
-- Procedure: wms_usuario_detalle
-- Un solo usuario, para precargar el popup "Editar Usuario".
-- --------------------------------------------------------
CREATE PROCEDURE wms_usuario_detalle (
  IN p_pk_user INT
)
BEGIN
  SELECT
    u.pk_user,
    u.name,
    u.last_name,
    u.email,
    u.status,
    u.fk_business,
    u.fk_rol,
    r.rol_clave,
    u.fk_priorato
  FROM users u
  LEFT JOIN wms_catalogo_roles r ON r.id_rol = u.fk_rol
  WHERE u.pk_user = p_pk_user;
END$$


-- --------------------------------------------------------
-- Procedure: wms_usuario_pantallas_listar_por_usuario
-- Pantallas asignadas a un usuario (rol "Usuario"), para marcar el checklist al editar.
-- --------------------------------------------------------
CREATE PROCEDURE wms_usuario_pantallas_listar_por_usuario (
  IN p_fk_user INT
)
BEGIN
  SELECT fk_pantalla
  FROM wms_usuario_pantallas
  WHERE fk_user = p_fk_user
    AND activo = 1;
END$$


-- --------------------------------------------------------
-- Procedure: wms_usuario_insertar
-- Da de alta una sub-cuenta (Maestra Priorato o Usuario) DESDE el modulo "Usuarios" del Dashboard
-- -- a diferencia de accounts_addNewUser (el alta PUBLICA de newaccount.php, que no toca
-- fk_rol/fk_priorato/fk_creado_por), esta la crea YA ACTIVA (status=1): no hay flujo de
-- confirmacion por correo porque quien la da de alta ya es una cuenta autenticada y confiable.
-- --------------------------------------------------------
CREATE PROCEDURE wms_usuario_insertar (
  IN p_name         VARCHAR(100),
  IN p_last_name    VARCHAR(100),
  IN p_email        VARCHAR(200),
  IN p_pass_hash    VARCHAR(255),
  IN p_fk_business  INT,
  IN p_fk_rol       INT UNSIGNED,
  IN p_fk_priorato  INT UNSIGNED,
  IN p_fk_creado_por INT
)
BEGIN
  INSERT INTO users (name, last_name, email, status, fk_business, fk_rol, fk_priorato, fk_creado_por)
  VALUES (p_name, p_last_name, p_email, 1, p_fk_business, p_fk_rol, p_fk_priorato, p_fk_creado_por);

  SET @newPkUser = LAST_INSERT_ID();

  INSERT INTO user_login (fk_user, email, pass)
  VALUES (@newPkUser, p_email, p_pass_hash);

  SELECT
    u.pk_user, u.name, u.last_name, u.email, u.status,
    u.fk_business, u.fk_rol, r.rol_clave, r.rol_nombre, u.fk_priorato, p.priorato_nombre
  FROM users u
  LEFT JOIN wms_catalogo_roles r ON r.id_rol = u.fk_rol
  LEFT JOIN wms_prioratos p ON p.id_priorato = u.fk_priorato
  WHERE u.pk_user = @newPkUser;
END$$


-- --------------------------------------------------------
-- Procedure: wms_usuario_actualizar
-- Edicion de una sub-cuenta ya existente (nombre/correo/rol/priorato) -- NO cambia la contraseña
-- (eso quedaria para un flujo de "recuperar contraseña" aparte, no en el alcance de esta fase).
-- --------------------------------------------------------
CREATE PROCEDURE wms_usuario_actualizar (
  IN p_pk_user     INT,
  IN p_name        VARCHAR(100),
  IN p_last_name   VARCHAR(100),
  IN p_email       VARCHAR(200),
  IN p_fk_rol      INT UNSIGNED,
  IN p_fk_priorato INT UNSIGNED,
  IN p_pass_hash   VARCHAR(255)
)
BEGIN
  UPDATE users
  SET name = p_name,
      last_name = p_last_name,
      email = p_email,
      fk_rol = p_fk_rol,
      fk_priorato = p_fk_priorato
  WHERE pk_user = p_pk_user;

  -- p_pass_hash llega NULL si la Maestra dejó el campo en blanco -- COALESCE conserva la
  -- contraseña actual en ese caso (mismo patrón ya usado en PaypalCuentas::valideParms2ActualizarCuenta()).
  UPDATE user_login
  SET email = p_email,
      pass = COALESCE(p_pass_hash, pass)
  WHERE fk_user = p_pk_user;

  SELECT
    u.pk_user, u.name, u.last_name, u.email, u.status,
    u.fk_business, u.fk_rol, r.rol_clave, r.rol_nombre, u.fk_priorato, p.priorato_nombre
  FROM users u
  LEFT JOIN wms_catalogo_roles r ON r.id_rol = u.fk_rol
  LEFT JOIN wms_prioratos p ON p.id_priorato = u.fk_priorato
  WHERE u.pk_user = p_pk_user;
END$$


-- --------------------------------------------------------
-- Procedure: wms_usuario_actualizar_estatus
-- Activa/desactiva una sub-cuenta (switch en la tarjeta del listado, mismo patron que
-- DonacionesCuentasDeposito::valideParms2ActualizarStatusCuenta()).
-- --------------------------------------------------------
CREATE PROCEDURE wms_usuario_actualizar_estatus (
  IN p_pk_user INT,
  IN p_status  TINYINT
)
BEGIN
  UPDATE users SET status = p_status WHERE pk_user = p_pk_user;

  SELECT pk_user, status FROM users WHERE pk_user = p_pk_user;
END$$


-- --------------------------------------------------------
-- Procedure: wms_usuario_pantallas_eliminar_por_usuario
-- Borra TODOS los permisos de pantalla de un usuario -- primer paso al reconciliar el checklist en
-- cada edicion (mismo patron que wms_donaciones_montos_sugeridos_eliminar_por_proyecto).
-- --------------------------------------------------------
CREATE PROCEDURE wms_usuario_pantallas_eliminar_por_usuario (
  IN p_fk_user INT
)
BEGIN
  DELETE FROM wms_usuario_pantallas WHERE fk_user = p_fk_user;
END$$


-- --------------------------------------------------------
-- Procedure: wms_usuario_pantalla_asignar
-- Asigna UNA pantalla a un usuario. El controller la llama una vez por cada pantalla marcada en el
-- checklist (o por cada fila del catalogo completo, si el rol es maestra_priorato).
-- --------------------------------------------------------
CREATE PROCEDURE wms_usuario_pantalla_asignar (
  IN p_fk_user     INT,
  IN p_fk_pantalla INT UNSIGNED
)
BEGIN
  INSERT INTO wms_usuario_pantallas (fk_user, fk_pantalla, activo)
  VALUES (p_fk_user, p_fk_pantalla, 1);
END$$


-- --------------------------------------------------------
-- Procedure: wms_usuario_eliminar
-- Hard delete de una sub-cuenta (boton de basura del listado). `user_login`/`user_session` son
-- tablas legacy SIN foreign key hacia `users` -- hay que borrarlas a mano para no dejar filas
-- huerfanas. `wms_usuario_pantallas` SI tiene ON DELETE CASCADE (ver wms_usuarios_roles.tables.sql),
-- esa se limpia sola.
-- --------------------------------------------------------
CREATE PROCEDURE wms_usuario_eliminar (
  IN p_pk_user INT
)
BEGIN
  DELETE FROM user_login WHERE fk_user = p_pk_user;
  DELETE FROM user_session WHERE fk_user = p_pk_user;
  DELETE FROM users WHERE pk_user = p_pk_user;
END$$


-- --------------------------------------------------------
-- Procedure: wms_usuario_pantallas_listar_claves_por_usuario
-- FASE 2 -- control de acceso por pantalla. Regresa directo el pantalla_clave (no el id) de las
-- pantallas permitidas a un usuario con rol 'usuario' -- Usuarios::obtenerPantallasPermitidasSesion()
-- la usa para decidir qué oculta el menú y qué bloquea cada ventana/endpoint. Para
-- maestra_distrito/maestra_priorato NO se usa este procedure (tienen acceso fijo a todas).
-- --------------------------------------------------------
CREATE PROCEDURE wms_usuario_pantallas_listar_claves_por_usuario (
  IN p_fk_user INT
)
BEGIN
  SELECT cp.pantalla_clave
  FROM wms_usuario_pantallas up
  INNER JOIN wms_catalogo_pantallas cp ON cp.id_pantalla = up.fk_pantalla
  WHERE up.fk_user = p_fk_user
    AND up.activo = 1
    AND cp.status = 1;
END$$


-- --------------------------------------------------------
-- Procedure: wms_capilla_resolver_alcance
-- FASE 2 -- Horarios de Misa. Resuelve a qué distrito/priorato pertenece una capilla, para que
-- HorariosMisa::class.php pueda validar (antes de insertar/actualizar/eliminar un horario) que esa
-- capilla SÍ es del distrito/priorato de quien está en sesión -- hoy no se validaba nada.
-- --------------------------------------------------------
CREATE PROCEDURE wms_capilla_resolver_alcance (
  IN p_fk_capilla INT UNSIGNED
)
BEGIN
  SELECT c.id_capilla, p.id_priorato, p.fk_distrito
  FROM wms_capillas c
  INNER JOIN wms_prioratos p ON p.id_priorato = c.fk_priorato
  WHERE c.id_capilla = p_fk_capilla
    AND c.status = 1
    AND p.status = 1;
END$$

DELIMITER ;

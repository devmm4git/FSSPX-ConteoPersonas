-- ============================================================
-- MODULO: Donaciones - Integraciones Stripe (multi-cuenta) - Procedures
-- Requiere que las tablas de wms_donaciones_stripe_cuentas.tables.sql y
-- wms_donaciones_cuentas_prioratos_multi.tables.sql (tabla puente
-- wms_donaciones_stripe_cuenta_prioratos) ya existan.
--
-- Los campos *_secret_key_cifrado / *_webhook_secret_cifrado viajan siempre YA cifrados desde
-- PHP (StripeCuentas::encriptar()) y se regresan siempre YA cifrados (nunca se desencriptan
-- dentro de SQL) -- el descifrado solo pasa en PHP, justo antes de usarlos para cobrar
-- (ver Donaciones::valideParms2GenerarPagoStripe()) o para el boton "Ver" del admin.
--
-- Alcance por priorato: una cuenta SIN filas en wms_donaciones_stripe_cuenta_prioratos es
-- "general" del distrito (visible para cualquier proyecto de ese distrito); una cuenta CON filas
-- ahi solo aplica a los prioratos marcados (puede ser más de uno a la vez). Ver
-- StripeCuentas::reconciliarPrioratosDeCuenta(), que valida que cada priorato marcado pertenezca
-- al mismo distrito de la cuenta antes de guardar.
--
-- La asignación cuenta<->proyecto YA NO se edita desde un checklist en este popup -- se sigue
-- haciendo únicamente desde el propio formulario de Nuevo/Editar Proyecto (fk_stripe_cuenta ahi).
-- wms_donaciones_stripe_cuenta_proyectos_asignados se conserva solo para pintar, en modo
-- lectura, los "chips" de "Usada en:" de cada tarjeta del admin.
-- ============================================================

DROP PROCEDURE IF EXISTS wms_donaciones_stripe_cuenta_insertar;
DROP PROCEDURE IF EXISTS wms_donaciones_stripe_cuenta_actualizar;
DROP PROCEDURE IF EXISTS wms_donaciones_stripe_cuentas_listar;
DROP PROCEDURE IF EXISTS wms_donaciones_stripe_cuentas_listar_por_distrito;
DROP PROCEDURE IF EXISTS wms_donaciones_stripe_cuenta_detalle;
DROP PROCEDURE IF EXISTS wms_donaciones_stripe_cuenta_proyectos_asignados;
DROP PROCEDURE IF EXISTS wms_donaciones_proyectos_desasignar_cuenta_stripe;
DROP PROCEDURE IF EXISTS wms_donaciones_proyecto_asignar_cuenta_stripe;
DROP PROCEDURE IF EXISTS wms_donaciones_proyectos_listar_para_asignar;
DROP PROCEDURE IF EXISTS wms_donaciones_stripe_cuenta_prioratos_asignados;
DROP PROCEDURE IF EXISTS wms_donaciones_stripe_cuenta_prioratos_eliminar;
DROP PROCEDURE IF EXISTS wms_donaciones_stripe_cuenta_priorato_asignar;

DELIMITER $$

-- --------------------------------------------------------
-- Procedure: wms_donaciones_stripe_cuenta_insertar
-- Si p_es_default=1, primero le quita el default a cualquier otra cuenta activa -- solo puede
-- haber una cuenta default a la vez (no se modela con una UNIQUE KEY: "cuando mucho una fila con
-- este valor" no se puede expresar así en SQL puro).
-- --------------------------------------------------------
CREATE PROCEDURE wms_donaciones_stripe_cuenta_insertar (
  IN p_fk_distrito                 INT UNSIGNED,
  IN p_nombre_cuenta               VARCHAR(150),
  IN p_descripcion                 TEXT,
  IN p_modo_activo                 ENUM('live','test'),
  IN p_es_default                  TINYINT(1),
  IN p_live_publishable_key        VARCHAR(255),
  IN p_live_secret_key_cifrado     TEXT,
  IN p_live_webhook_secret_cifrado TEXT,
  IN p_test_publishable_key        VARCHAR(255),
  IN p_test_secret_key_cifrado     TEXT,
  IN p_test_webhook_secret_cifrado TEXT
)
BEGIN
  IF p_es_default = 1 THEN
    UPDATE wms_donaciones_stripe_cuentas SET es_default = 0 WHERE status = 1;
  END IF;

  INSERT INTO wms_donaciones_stripe_cuentas (
    fk_distrito, nombre_cuenta, descripcion, modo_activo, es_default,
    live_publishable_key, live_secret_key_cifrado, live_webhook_secret_cifrado,
    test_publishable_key, test_secret_key_cifrado, test_webhook_secret_cifrado
  ) VALUES (
    p_fk_distrito, p_nombre_cuenta, p_descripcion, p_modo_activo, p_es_default,
    p_live_publishable_key, p_live_secret_key_cifrado, p_live_webhook_secret_cifrado,
    p_test_publishable_key, p_test_secret_key_cifrado, p_test_webhook_secret_cifrado
  );

  SELECT
    c.id_cuenta_stripe, c.fk_distrito, d.distrito_pais,
    c.nombre_cuenta, c.descripcion, c.modo_activo, c.es_default,
    c.live_publishable_key, c.live_secret_key_cifrado, c.live_webhook_secret_cifrado,
    c.test_publishable_key, c.test_secret_key_cifrado, c.test_webhook_secret_cifrado,
    c.fecha_registro
  FROM wms_donaciones_stripe_cuentas c
  INNER JOIN wms_distritos d ON d.id_distrito = c.fk_distrito
  WHERE c.id_cuenta_stripe = LAST_INSERT_ID();
END$$


-- --------------------------------------------------------
-- Procedure: wms_donaciones_stripe_cuenta_actualizar
-- Los campos *_cifrado son opcionales al actualizar (si vienen NULL, se conserva lo que ya
-- había -- así el admin puede editar solo el nombre/descripcion sin verse obligado a
-- recapturar las 4 llaves cada vez que edita).
-- --------------------------------------------------------
CREATE PROCEDURE wms_donaciones_stripe_cuenta_actualizar (
  IN p_id_cuenta_stripe            INT UNSIGNED,
  IN p_fk_distrito                 INT UNSIGNED,
  IN p_nombre_cuenta               VARCHAR(150),
  IN p_descripcion                 TEXT,
  IN p_modo_activo                 ENUM('live','test'),
  IN p_es_default                  TINYINT(1),
  IN p_live_publishable_key        VARCHAR(255),
  IN p_live_secret_key_cifrado     TEXT,
  IN p_live_webhook_secret_cifrado TEXT,
  IN p_test_publishable_key        VARCHAR(255),
  IN p_test_secret_key_cifrado     TEXT,
  IN p_test_webhook_secret_cifrado TEXT
)
BEGIN
  IF p_es_default = 1 THEN
    UPDATE wms_donaciones_stripe_cuentas SET es_default = 0 WHERE status = 1 AND id_cuenta_stripe != p_id_cuenta_stripe;
  END IF;

  UPDATE wms_donaciones_stripe_cuentas
  SET
    fk_distrito = p_fk_distrito,
    nombre_cuenta = p_nombre_cuenta,
    descripcion = p_descripcion,
    modo_activo = p_modo_activo,
    es_default = p_es_default,
    live_publishable_key = p_live_publishable_key,
    live_secret_key_cifrado = COALESCE(p_live_secret_key_cifrado, live_secret_key_cifrado),
    live_webhook_secret_cifrado = COALESCE(p_live_webhook_secret_cifrado, live_webhook_secret_cifrado),
    test_publishable_key = p_test_publishable_key,
    test_secret_key_cifrado = COALESCE(p_test_secret_key_cifrado, test_secret_key_cifrado),
    test_webhook_secret_cifrado = COALESCE(p_test_webhook_secret_cifrado, test_webhook_secret_cifrado)
  WHERE id_cuenta_stripe = p_id_cuenta_stripe
    AND status = 1;

  SELECT
    c.id_cuenta_stripe, c.fk_distrito, d.distrito_pais,
    c.nombre_cuenta, c.descripcion, c.modo_activo, c.es_default,
    c.live_publishable_key, c.live_secret_key_cifrado, c.live_webhook_secret_cifrado,
    c.test_publishable_key, c.test_secret_key_cifrado, c.test_webhook_secret_cifrado,
    c.fecha_registro
  FROM wms_donaciones_stripe_cuentas c
  INNER JOIN wms_distritos d ON d.id_distrito = c.fk_distrito
  WHERE c.id_cuenta_stripe = p_id_cuenta_stripe;
END$$


-- --------------------------------------------------------
-- Procedure: wms_donaciones_stripe_cuentas_listar
-- Lista todas las cuentas activas. Los *_cifrado viajan tal cual (cifrados) -- PHP los enmascara
-- (ej. "••••881c") para pintar la tarjeta sin desencriptar nada de más.
-- --------------------------------------------------------
CREATE PROCEDURE wms_donaciones_stripe_cuentas_listar ()
BEGIN
  SELECT
    c.id_cuenta_stripe, c.fk_distrito, d.distrito_pais,
    c.nombre_cuenta, c.descripcion, c.modo_activo, c.es_default,
    c.live_publishable_key, c.live_secret_key_cifrado, c.live_webhook_secret_cifrado,
    c.test_publishable_key, c.test_secret_key_cifrado, c.test_webhook_secret_cifrado,
    c.fecha_registro
  FROM wms_donaciones_stripe_cuentas c
  INNER JOIN wms_distritos d ON d.id_distrito = c.fk_distrito
  WHERE c.status = 1
  ORDER BY c.es_default DESC, c.fecha_registro ASC;
END$$


-- --------------------------------------------------------
-- Procedure: wms_donaciones_stripe_cuentas_listar_por_distrito
-- Listado ligero (id + nombre + es_default + lista de prioratos, sin credenciales) de las cuentas
-- activas de UN distrito -- para el <select> "Cuentas Stripe" del formulario "Nuevo Proyecto"
-- (dash.donaciones.php). A diferencia de wms_donaciones_stripe_cuentas_listar, este SI filtra por
-- distrito: la administracion de "Integraciones Stripe" es una vista global (cualquier admin ve
-- todas las cuentas), pero al capturar un proyecto solo debe ofrecerse la(s) cuenta(s) del propio
-- distrito del usuario (ver Donaciones::valideParms2ConsultarCuentasStripeDelDistrito()).
--
-- prioratos_ids regresa "" (cuenta general, aplica a todo el distrito) o una lista separada por
-- comas de los id_priorato a los que la cuenta SI aplica -- el filtrado fino de "¿esta cuenta
-- aplica al priorato elegido en el formulario?" lo hace el frontend (dash.donaciones.alta.js), no
-- este procedure: el <select> "Priorato" puede cambiar en vivo sin volver a pedir este listado.
-- --------------------------------------------------------
CREATE PROCEDURE wms_donaciones_stripe_cuentas_listar_por_distrito (
  IN p_fk_distrito INT UNSIGNED
)
BEGIN
  SELECT
    c.id_cuenta_stripe, c.nombre_cuenta, c.es_default,
    (
      SELECT GROUP_CONCAT(cp.fk_priorato ORDER BY cp.fk_priorato)
      FROM wms_donaciones_stripe_cuenta_prioratos cp
      WHERE cp.fk_cuenta_stripe = c.id_cuenta_stripe
    ) AS prioratos_ids
  FROM wms_donaciones_stripe_cuentas c
  WHERE c.fk_distrito = p_fk_distrito
    AND c.status = 1
  ORDER BY c.es_default DESC, c.nombre_cuenta ASC;
END$$


-- --------------------------------------------------------
-- Procedure: wms_donaciones_stripe_cuenta_detalle
-- Una sola cuenta, para precargar el popup "Editar".
-- --------------------------------------------------------
CREATE PROCEDURE wms_donaciones_stripe_cuenta_detalle (
  IN p_id_cuenta_stripe INT UNSIGNED
)
BEGIN
  SELECT
    c.id_cuenta_stripe, c.fk_distrito, d.distrito_pais,
    c.nombre_cuenta, c.descripcion, c.modo_activo, c.es_default,
    c.live_publishable_key, c.live_secret_key_cifrado, c.live_webhook_secret_cifrado,
    c.test_publishable_key, c.test_secret_key_cifrado, c.test_webhook_secret_cifrado,
    c.fecha_registro
  FROM wms_donaciones_stripe_cuentas c
  INNER JOIN wms_distritos d ON d.id_distrito = c.fk_distrito
  WHERE c.id_cuenta_stripe = p_id_cuenta_stripe
    AND c.status = 1;
END$$


-- --------------------------------------------------------
-- Procedure: wms_donaciones_stripe_cuenta_proyectos_asignados
-- Proyectos que actualmente usan esta cuenta -- solo para pintar, en modo lectura, los chips de
-- "Usada en:" de cada tarjeta del admin (la asignación en sí se captura en el formulario de
-- Nuevo/Editar Proyecto, no aquí).
-- --------------------------------------------------------
CREATE PROCEDURE wms_donaciones_stripe_cuenta_proyectos_asignados (
  IN p_id_cuenta_stripe INT UNSIGNED
)
BEGIN
  SELECT id_proyecto, proyecto_titulo
  FROM wms_donaciones_proyectos
  WHERE fk_stripe_cuenta = p_id_cuenta_stripe
    AND status = 1
  ORDER BY proyecto_titulo;
END$$


-- --------------------------------------------------------
-- Procedure: wms_donaciones_stripe_cuenta_prioratos_asignados
-- Prioratos a los que actualmente aplica una cuenta (0 filas = general, aplica a todo el
-- distrito) -- para preseleccionar el checklist de prioratos del popup "Editar" y para armar el
-- badge de la tarjeta.
-- --------------------------------------------------------
CREATE PROCEDURE wms_donaciones_stripe_cuenta_prioratos_asignados (
  IN p_id_cuenta_stripe INT UNSIGNED
)
BEGIN
  SELECT pr.id_priorato, pr.priorato_nombre
  FROM wms_donaciones_stripe_cuenta_prioratos cp
  INNER JOIN wms_prioratos pr ON pr.id_priorato = cp.fk_priorato
  WHERE cp.fk_cuenta_stripe = p_id_cuenta_stripe
  ORDER BY pr.priorato_nombre;
END$$


-- --------------------------------------------------------
-- Procedure: wms_donaciones_stripe_cuenta_prioratos_eliminar
-- Quita todas las relaciones priorato<->cuenta vigentes -- primer paso para reconciliar el
-- checklist al guardar el popup (igual que wms_donaciones_montos_sugeridos_eliminar_por_proyecto
-- limpia antes de reinsertar).
-- --------------------------------------------------------
CREATE PROCEDURE wms_donaciones_stripe_cuenta_prioratos_eliminar (
  IN p_id_cuenta_stripe INT UNSIGNED
)
BEGIN
  DELETE FROM wms_donaciones_stripe_cuenta_prioratos
  WHERE fk_cuenta_stripe = p_id_cuenta_stripe;
END$$


-- --------------------------------------------------------
-- Procedure: wms_donaciones_stripe_cuenta_priorato_asignar
-- Marca un priorato como válido para una cuenta. El controller la llama una vez por cada priorato
-- marcado en el checklist del popup, después de limpiar las relaciones vigentes.
-- --------------------------------------------------------
CREATE PROCEDURE wms_donaciones_stripe_cuenta_priorato_asignar (
  IN p_id_cuenta_stripe INT UNSIGNED,
  IN p_id_priorato      INT UNSIGNED
)
BEGIN
  INSERT INTO wms_donaciones_stripe_cuenta_prioratos (fk_cuenta_stripe, fk_priorato)
  VALUES (p_id_cuenta_stripe, p_id_priorato);
END$$

DELIMITER ;

-- ============================================================
-- MODULO: Donaciones - Integraciones PayPal (multi-cuenta) - Procedures
-- Requiere que la tabla de wms_donaciones_paypal_cuentas.tables.sql y
-- wms_donaciones_cuentas_prioratos_multi.tables.sql (tabla puente
-- wms_donaciones_paypal_cuenta_prioratos) ya existan.
--
-- El campo *_client_secret_cifrado viaja siempre YA cifrado desde PHP
-- (PaypalCuentas::encriptar()) y se regresa siempre YA cifrado (nunca se descifra dentro de
-- SQL) -- el descifrado solo pasa en PHP, justo antes de usarlo para pedir el token OAuth2 de
-- PayPal (ver PaypalCuentas::obtenerCredencialesParaProyecto()) o para el boton "Ver" del admin.
--
-- Alcance por priorato: mismo criterio que wms_donaciones_stripe_cuentas.procedures.sql -- una
-- cuenta SIN filas en wms_donaciones_paypal_cuenta_prioratos es "general" del distrito; una
-- cuenta CON filas ahi solo aplica a los prioratos marcados (puede ser más de uno a la vez).
--
-- La asignación cuenta<->proyecto YA NO se edita desde un checklist en este popup -- se sigue
-- haciendo únicamente desde el propio formulario de Nuevo/Editar Proyecto (fk_paypal_cuenta ahi).
-- wms_donaciones_paypal_cuenta_proyectos_asignados se conserva solo para pintar, en modo
-- lectura, los "chips" de "Usada en:" de cada tarjeta del admin.
-- ============================================================

DROP PROCEDURE IF EXISTS wms_donaciones_paypal_cuenta_insertar;
DROP PROCEDURE IF EXISTS wms_donaciones_paypal_cuenta_actualizar;
DROP PROCEDURE IF EXISTS wms_donaciones_paypal_cuentas_listar;
DROP PROCEDURE IF EXISTS wms_donaciones_paypal_cuentas_listar_por_distrito;
DROP PROCEDURE IF EXISTS wms_donaciones_paypal_cuenta_detalle;
DROP PROCEDURE IF EXISTS wms_donaciones_paypal_cuenta_proyectos_asignados;
DROP PROCEDURE IF EXISTS wms_donaciones_proyectos_desasignar_cuenta_paypal;
DROP PROCEDURE IF EXISTS wms_donaciones_proyecto_asignar_cuenta_paypal;
DROP PROCEDURE IF EXISTS wms_donaciones_proyectos_listar_para_asignar_paypal;
DROP PROCEDURE IF EXISTS wms_donaciones_paypal_cuenta_prioratos_asignados;
DROP PROCEDURE IF EXISTS wms_donaciones_paypal_cuenta_prioratos_eliminar;
DROP PROCEDURE IF EXISTS wms_donaciones_paypal_cuenta_priorato_asignar;

DELIMITER $$

-- --------------------------------------------------------
-- Procedure: wms_donaciones_paypal_cuenta_insertar
-- Si p_es_default=1, primero le quita el default a cualquier otra cuenta activa -- solo puede
-- haber una cuenta default a la vez (mismo criterio que wms_donaciones_stripe_cuenta_insertar).
-- --------------------------------------------------------
CREATE PROCEDURE wms_donaciones_paypal_cuenta_insertar (
  IN p_fk_distrito                INT UNSIGNED,
  IN p_nombre_cuenta               VARCHAR(150),
  IN p_descripcion                 TEXT,
  IN p_modo_activo                 ENUM('live','test'),
  IN p_es_default                  TINYINT(1),
  IN p_live_client_id              VARCHAR(255),
  IN p_live_client_secret_cifrado  TEXT,
  IN p_live_webhook_id             VARCHAR(255),
  IN p_test_client_id              VARCHAR(255),
  IN p_test_client_secret_cifrado  TEXT,
  IN p_test_webhook_id             VARCHAR(255)
)
BEGIN
  IF p_es_default = 1 THEN
    UPDATE wms_donaciones_paypal_cuentas SET es_default = 0 WHERE status = 1;
  END IF;

  INSERT INTO wms_donaciones_paypal_cuentas (
    fk_distrito, nombre_cuenta, descripcion, modo_activo, es_default,
    live_client_id, live_client_secret_cifrado, live_webhook_id,
    test_client_id, test_client_secret_cifrado, test_webhook_id
  ) VALUES (
    p_fk_distrito, p_nombre_cuenta, p_descripcion, p_modo_activo, p_es_default,
    p_live_client_id, p_live_client_secret_cifrado, p_live_webhook_id,
    p_test_client_id, p_test_client_secret_cifrado, p_test_webhook_id
  );

  SELECT
    c.id_cuenta_paypal, c.fk_distrito, d.distrito_pais,
    c.nombre_cuenta, c.descripcion, c.modo_activo, c.es_default,
    c.live_client_id, c.live_client_secret_cifrado, c.live_webhook_id,
    c.test_client_id, c.test_client_secret_cifrado, c.test_webhook_id,
    c.fecha_registro
  FROM wms_donaciones_paypal_cuentas c
  INNER JOIN wms_distritos d ON d.id_distrito = c.fk_distrito
  WHERE c.id_cuenta_paypal = LAST_INSERT_ID();
END$$


-- --------------------------------------------------------
-- Procedure: wms_donaciones_paypal_cuenta_actualizar
-- El campo *_client_secret_cifrado es opcional al actualizar (si viene NULL, se conserva lo que
-- ya habia -- COALESCE, mismo criterio que wms_donaciones_stripe_cuenta_actualizar). Los Webhook
-- ID/Client ID SI se sobreescriben siempre tal cual llegan: no son secretos, no hace falta
-- "conservarlos" si el admin los deja en blanco a proposito para borrarlos.
-- --------------------------------------------------------
CREATE PROCEDURE wms_donaciones_paypal_cuenta_actualizar (
  IN p_id_cuenta_paypal            INT UNSIGNED,
  IN p_fk_distrito                 INT UNSIGNED,
  IN p_nombre_cuenta               VARCHAR(150),
  IN p_descripcion                 TEXT,
  IN p_modo_activo                 ENUM('live','test'),
  IN p_es_default                  TINYINT(1),
  IN p_live_client_id              VARCHAR(255),
  IN p_live_client_secret_cifrado  TEXT,
  IN p_live_webhook_id             VARCHAR(255),
  IN p_test_client_id              VARCHAR(255),
  IN p_test_client_secret_cifrado  TEXT,
  IN p_test_webhook_id             VARCHAR(255)
)
BEGIN
  IF p_es_default = 1 THEN
    UPDATE wms_donaciones_paypal_cuentas SET es_default = 0 WHERE status = 1 AND id_cuenta_paypal != p_id_cuenta_paypal;
  END IF;

  UPDATE wms_donaciones_paypal_cuentas
  SET
    fk_distrito = p_fk_distrito,
    nombre_cuenta = p_nombre_cuenta,
    descripcion = p_descripcion,
    modo_activo = p_modo_activo,
    es_default = p_es_default,
    live_client_id = p_live_client_id,
    live_client_secret_cifrado = COALESCE(p_live_client_secret_cifrado, live_client_secret_cifrado),
    live_webhook_id = p_live_webhook_id,
    test_client_id = p_test_client_id,
    test_client_secret_cifrado = COALESCE(p_test_client_secret_cifrado, test_client_secret_cifrado),
    test_webhook_id = p_test_webhook_id
  WHERE id_cuenta_paypal = p_id_cuenta_paypal
    AND status = 1;

  SELECT
    c.id_cuenta_paypal, c.fk_distrito, d.distrito_pais,
    c.nombre_cuenta, c.descripcion, c.modo_activo, c.es_default,
    c.live_client_id, c.live_client_secret_cifrado, c.live_webhook_id,
    c.test_client_id, c.test_client_secret_cifrado, c.test_webhook_id,
    c.fecha_registro
  FROM wms_donaciones_paypal_cuentas c
  INNER JOIN wms_distritos d ON d.id_distrito = c.fk_distrito
  WHERE c.id_cuenta_paypal = p_id_cuenta_paypal;
END$$


-- --------------------------------------------------------
-- Procedure: wms_donaciones_paypal_cuentas_listar
-- Lista todas las cuentas activas. El *_cifrado viaja tal cual (cifrado) -- PHP lo enmascara
-- (ej. "••••881c") para pintar la tarjeta sin desencriptar nada de mas.
-- --------------------------------------------------------
CREATE PROCEDURE wms_donaciones_paypal_cuentas_listar ()
BEGIN
  SELECT
    c.id_cuenta_paypal, c.fk_distrito, d.distrito_pais,
    c.nombre_cuenta, c.descripcion, c.modo_activo, c.es_default,
    c.live_client_id, c.live_client_secret_cifrado, c.live_webhook_id,
    c.test_client_id, c.test_client_secret_cifrado, c.test_webhook_id,
    c.fecha_registro
  FROM wms_donaciones_paypal_cuentas c
  INNER JOIN wms_distritos d ON d.id_distrito = c.fk_distrito
  WHERE c.status = 1
  ORDER BY c.es_default DESC, c.fecha_registro ASC;
END$$


-- --------------------------------------------------------
-- Procedure: wms_donaciones_paypal_cuentas_listar_por_distrito
-- Listado ligero (id + nombre + es_default + lista de prioratos, sin credenciales) de las cuentas
-- activas de UN distrito -- para el <select> "Cuenta Paypal" del formulario "Nuevo Proyecto".
-- El filtrado fino por priorato (¿aplica al priorato elegido en el formulario?) lo hace el
-- frontend, mismo criterio que wms_donaciones_stripe_cuentas_listar_por_distrito.
-- --------------------------------------------------------
CREATE PROCEDURE wms_donaciones_paypal_cuentas_listar_por_distrito (
  IN p_fk_distrito INT UNSIGNED
)
BEGIN
  SELECT
    c.id_cuenta_paypal, c.nombre_cuenta, c.es_default,
    (
      SELECT GROUP_CONCAT(cp.fk_priorato ORDER BY cp.fk_priorato)
      FROM wms_donaciones_paypal_cuenta_prioratos cp
      WHERE cp.fk_cuenta_paypal = c.id_cuenta_paypal
    ) AS prioratos_ids
  FROM wms_donaciones_paypal_cuentas c
  WHERE c.fk_distrito = p_fk_distrito
    AND c.status = 1
  ORDER BY c.es_default DESC, c.nombre_cuenta ASC;
END$$


-- --------------------------------------------------------
-- Procedure: wms_donaciones_paypal_cuenta_detalle
-- Una sola cuenta, para precargar el popup "Editar".
-- --------------------------------------------------------
CREATE PROCEDURE wms_donaciones_paypal_cuenta_detalle (
  IN p_id_cuenta_paypal INT UNSIGNED
)
BEGIN
  SELECT
    c.id_cuenta_paypal, c.fk_distrito, d.distrito_pais,
    c.nombre_cuenta, c.descripcion, c.modo_activo, c.es_default,
    c.live_client_id, c.live_client_secret_cifrado, c.live_webhook_id,
    c.test_client_id, c.test_client_secret_cifrado, c.test_webhook_id,
    c.fecha_registro
  FROM wms_donaciones_paypal_cuentas c
  INNER JOIN wms_distritos d ON d.id_distrito = c.fk_distrito
  WHERE c.id_cuenta_paypal = p_id_cuenta_paypal
    AND c.status = 1;
END$$


-- --------------------------------------------------------
-- Procedure: wms_donaciones_paypal_cuenta_proyectos_asignados
-- Proyectos que actualmente usan esta cuenta -- solo para pintar, en modo lectura, los chips de
-- "Usada en:" de cada tarjeta del admin (la asignación en sí se captura en el formulario de
-- Nuevo/Editar Proyecto, no aquí).
-- --------------------------------------------------------
CREATE PROCEDURE wms_donaciones_paypal_cuenta_proyectos_asignados (
  IN p_id_cuenta_paypal INT UNSIGNED
)
BEGIN
  SELECT id_proyecto, proyecto_titulo
  FROM wms_donaciones_proyectos
  WHERE fk_paypal_cuenta = p_id_cuenta_paypal
    AND status = 1
  ORDER BY proyecto_titulo;
END$$


-- --------------------------------------------------------
-- Procedure: wms_donaciones_paypal_cuenta_prioratos_asignados
-- Prioratos a los que actualmente aplica una cuenta (0 filas = general, aplica a todo el
-- distrito) -- para preseleccionar el checklist de prioratos del popup "Editar" y para armar el
-- badge de la tarjeta.
-- --------------------------------------------------------
CREATE PROCEDURE wms_donaciones_paypal_cuenta_prioratos_asignados (
  IN p_id_cuenta_paypal INT UNSIGNED
)
BEGIN
  SELECT pr.id_priorato, pr.priorato_nombre
  FROM wms_donaciones_paypal_cuenta_prioratos cp
  INNER JOIN wms_prioratos pr ON pr.id_priorato = cp.fk_priorato
  WHERE cp.fk_cuenta_paypal = p_id_cuenta_paypal
  ORDER BY pr.priorato_nombre;
END$$


-- --------------------------------------------------------
-- Procedure: wms_donaciones_paypal_cuenta_prioratos_eliminar
-- Quita todas las relaciones priorato<->cuenta vigentes -- primer paso para reconciliar el
-- checklist al guardar el popup (mismo patron que wms_donaciones_stripe_cuenta_prioratos_eliminar).
-- --------------------------------------------------------
CREATE PROCEDURE wms_donaciones_paypal_cuenta_prioratos_eliminar (
  IN p_id_cuenta_paypal INT UNSIGNED
)
BEGIN
  DELETE FROM wms_donaciones_paypal_cuenta_prioratos
  WHERE fk_cuenta_paypal = p_id_cuenta_paypal;
END$$


-- --------------------------------------------------------
-- Procedure: wms_donaciones_paypal_cuenta_priorato_asignar
-- Marca un priorato como válido para una cuenta. El controller la llama una vez por cada priorato
-- marcado en el checklist del popup, después de limpiar las relaciones vigentes.
-- --------------------------------------------------------
CREATE PROCEDURE wms_donaciones_paypal_cuenta_priorato_asignar (
  IN p_id_cuenta_paypal INT UNSIGNED,
  IN p_id_priorato      INT UNSIGNED
)
BEGIN
  INSERT INTO wms_donaciones_paypal_cuenta_prioratos (fk_cuenta_paypal, fk_priorato)
  VALUES (p_id_cuenta_paypal, p_id_priorato);
END$$

DELIMITER ;

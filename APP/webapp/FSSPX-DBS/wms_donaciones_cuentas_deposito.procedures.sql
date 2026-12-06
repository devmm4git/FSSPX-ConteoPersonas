-- ============================================================
-- MODULO: Donaciones - Cuentas Bancarias para Depósito y SPEI - Procedures
-- Requiere que la tabla de wms_donaciones_cuentas_deposito.tables.sql y
-- wms_donaciones_cuentas_prioratos_multi.tables.sql (tabla puente
-- wms_donaciones_cuentas_deposito_prioratos) ya existan.
--
-- Alcance por priorato: una cuenta SIN filas en wms_donaciones_cuentas_deposito_prioratos es
-- global (visible para cualquier proyecto de cualquier distrito, el criterio original de esta
-- tabla); una cuenta CON filas ahi solo aplica a los prioratos marcados (puede ser más de uno a
-- la vez, incluso de distritos distintos -- esta tabla nunca tuvo fk_distrito propio).
-- ============================================================

DROP PROCEDURE IF EXISTS wms_donaciones_cuenta_deposito_insertar;
DROP PROCEDURE IF EXISTS wms_donaciones_cuenta_deposito_actualizar;
DROP PROCEDURE IF EXISTS wms_donaciones_cuenta_deposito_actualizar_status;
DROP PROCEDURE IF EXISTS wms_donaciones_cuentas_deposito_listar;
DROP PROCEDURE IF EXISTS wms_donaciones_cuenta_deposito_detalle;
DROP PROCEDURE IF EXISTS wms_donaciones_cuenta_deposito_prioratos_asignados;
DROP PROCEDURE IF EXISTS wms_donaciones_cuenta_deposito_prioratos_eliminar;
DROP PROCEDURE IF EXISTS wms_donaciones_cuenta_deposito_priorato_asignar;

DELIMITER $$

-- --------------------------------------------------------
-- Procedure: wms_donaciones_cuenta_deposito_insertar
-- --------------------------------------------------------
CREATE PROCEDURE wms_donaciones_cuenta_deposito_insertar (
  IN p_nombre_interno      VARCHAR(100),
  IN p_banco               VARCHAR(100),
  IN p_beneficiario        VARCHAR(150),
  IN p_numero_cuenta       VARCHAR(30),
  IN p_clabe_interbancaria VARCHAR(18),
  IN p_moneda              CHAR(3),
  IN p_sucursal            VARCHAR(100)
)
BEGIN
  INSERT INTO wms_donaciones_cuentas_deposito (
    nombre_interno, banco, beneficiario, numero_cuenta, clabe_interbancaria, moneda, sucursal
  ) VALUES (
    p_nombre_interno, p_banco, p_beneficiario, p_numero_cuenta, p_clabe_interbancaria, p_moneda, p_sucursal
  );

  SELECT
    c.id_cuenta_deposito, c.nombre_interno, c.banco,
    c.beneficiario, c.numero_cuenta, c.clabe_interbancaria, c.moneda, c.sucursal, c.status, c.fecha_registro
  FROM wms_donaciones_cuentas_deposito c
  WHERE c.id_cuenta_deposito = LAST_INSERT_ID();
END$$


-- --------------------------------------------------------
-- Procedure: wms_donaciones_cuenta_deposito_actualizar
-- --------------------------------------------------------
CREATE PROCEDURE wms_donaciones_cuenta_deposito_actualizar (
  IN p_id_cuenta_deposito  INT UNSIGNED,
  IN p_nombre_interno      VARCHAR(100),
  IN p_banco               VARCHAR(100),
  IN p_beneficiario        VARCHAR(150),
  IN p_numero_cuenta       VARCHAR(30),
  IN p_clabe_interbancaria VARCHAR(18),
  IN p_moneda              CHAR(3),
  IN p_sucursal            VARCHAR(100)
)
BEGIN
  UPDATE wms_donaciones_cuentas_deposito
  SET
    nombre_interno       = p_nombre_interno,
    banco                = p_banco,
    beneficiario         = p_beneficiario,
    numero_cuenta        = p_numero_cuenta,
    clabe_interbancaria  = p_clabe_interbancaria,
    moneda               = p_moneda,
    sucursal             = p_sucursal
  WHERE id_cuenta_deposito = p_id_cuenta_deposito
    AND status = 1;

  SELECT
    c.id_cuenta_deposito, c.nombre_interno, c.banco,
    c.beneficiario, c.numero_cuenta, c.clabe_interbancaria, c.moneda, c.sucursal, c.status, c.fecha_registro
  FROM wms_donaciones_cuentas_deposito c
  WHERE c.id_cuenta_deposito = p_id_cuenta_deposito;
END$$


-- --------------------------------------------------------
-- Procedure: wms_donaciones_cuenta_deposito_actualizar_status
-- Activa/desactiva una cuenta (soft delete) -- mismo botón "Desactivar" que el resto de los
-- listados administrativos de este módulo.
-- --------------------------------------------------------
CREATE PROCEDURE wms_donaciones_cuenta_deposito_actualizar_status (
  IN p_id_cuenta_deposito INT UNSIGNED,
  IN p_status             TINYINT(1)
)
BEGIN
  UPDATE wms_donaciones_cuentas_deposito
  SET status = p_status
  WHERE id_cuenta_deposito = p_id_cuenta_deposito;

  SELECT
    c.id_cuenta_deposito, c.nombre_interno, c.banco,
    c.beneficiario, c.numero_cuenta, c.clabe_interbancaria, c.moneda, c.sucursal, c.status, c.fecha_registro
  FROM wms_donaciones_cuentas_deposito c
  WHERE c.id_cuenta_deposito = p_id_cuenta_deposito;
END$$


-- --------------------------------------------------------
-- Procedure: wms_donaciones_cuentas_deposito_listar
-- Lista las cuentas activas -- usado tanto por la pantalla "Cuentas Bancarias para Depósito y
-- SPEI" (vista administrativa global, SIN filtrar por priorato: el admin debe ver y poder
-- editar todas) como por el <select> "Cuenta de Depósito" del formulario "Editar Proyecto".
-- prioratos_ids regresa "" (cuenta global) o una lista separada por comas de los id_priorato a
-- los que la cuenta SI aplica -- el filtrado fino de "¿esta cuenta aplica al priorato elegido en
-- el formulario?" lo hace el frontend (dash.donaciones.alta.js), mismo criterio que
-- wms_donaciones_stripe_cuentas_listar_por_distrito.
-- --------------------------------------------------------
CREATE PROCEDURE wms_donaciones_cuentas_deposito_listar ()
BEGIN
  SELECT
    c.id_cuenta_deposito, c.nombre_interno, c.banco,
    c.beneficiario, c.numero_cuenta, c.clabe_interbancaria, c.moneda, c.sucursal, c.status, c.fecha_registro,
    (
      SELECT GROUP_CONCAT(cp.fk_priorato ORDER BY cp.fk_priorato)
      FROM wms_donaciones_cuentas_deposito_prioratos cp
      WHERE cp.fk_cuenta_deposito = c.id_cuenta_deposito
    ) AS prioratos_ids
  FROM wms_donaciones_cuentas_deposito c
  WHERE c.status = 1
  ORDER BY c.nombre_interno ASC;
END$$


-- --------------------------------------------------------
-- Procedure: wms_donaciones_cuenta_deposito_detalle
-- Una sola cuenta -- usado para precargar el popup "Editar" y para pintar los datos bancarios
-- en mobile.dash.donaciones.pagoentransferencia.php (vía el proyecto -> fk_cuenta_deposito).
-- --------------------------------------------------------
CREATE PROCEDURE wms_donaciones_cuenta_deposito_detalle (
  IN p_id_cuenta_deposito INT UNSIGNED
)
BEGIN
  SELECT
    c.id_cuenta_deposito, c.nombre_interno, c.banco,
    c.beneficiario, c.numero_cuenta, c.clabe_interbancaria, c.moneda, c.sucursal, c.status, c.fecha_registro
  FROM wms_donaciones_cuentas_deposito c
  WHERE c.id_cuenta_deposito = p_id_cuenta_deposito
    AND c.status = 1;
END$$


-- --------------------------------------------------------
-- Procedure: wms_donaciones_cuenta_deposito_prioratos_asignados
-- Prioratos a los que actualmente aplica una cuenta (0 filas = global) -- para preseleccionar el
-- checklist de prioratos del popup "Editar" y para armar el badge de la tarjeta.
-- --------------------------------------------------------
CREATE PROCEDURE wms_donaciones_cuenta_deposito_prioratos_asignados (
  IN p_id_cuenta_deposito INT UNSIGNED
)
BEGIN
  SELECT pr.id_priorato, pr.priorato_nombre, pr.fk_distrito
  FROM wms_donaciones_cuentas_deposito_prioratos cp
  INNER JOIN wms_prioratos pr ON pr.id_priorato = cp.fk_priorato
  WHERE cp.fk_cuenta_deposito = p_id_cuenta_deposito
  ORDER BY pr.priorato_nombre;
END$$


-- --------------------------------------------------------
-- Procedure: wms_donaciones_cuenta_deposito_prioratos_eliminar
-- Quita todas las relaciones priorato<->cuenta vigentes -- primer paso para reconciliar el
-- checklist al guardar el popup (mismo patron que wms_donaciones_stripe_cuenta_prioratos_eliminar).
-- --------------------------------------------------------
CREATE PROCEDURE wms_donaciones_cuenta_deposito_prioratos_eliminar (
  IN p_id_cuenta_deposito INT UNSIGNED
)
BEGIN
  DELETE FROM wms_donaciones_cuentas_deposito_prioratos
  WHERE fk_cuenta_deposito = p_id_cuenta_deposito;
END$$


-- --------------------------------------------------------
-- Procedure: wms_donaciones_cuenta_deposito_priorato_asignar
-- Marca un priorato como válido para una cuenta. El controller la llama una vez por cada priorato
-- marcado en el checklist del popup, después de limpiar las relaciones vigentes.
-- --------------------------------------------------------
CREATE PROCEDURE wms_donaciones_cuenta_deposito_priorato_asignar (
  IN p_id_cuenta_deposito INT UNSIGNED,
  IN p_id_priorato        INT UNSIGNED
)
BEGIN
  INSERT INTO wms_donaciones_cuentas_deposito_prioratos (fk_cuenta_deposito, fk_priorato)
  VALUES (p_id_cuenta_deposito, p_id_priorato);
END$$

DELIMITER ;

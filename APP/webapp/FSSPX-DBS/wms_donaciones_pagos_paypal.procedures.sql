-- ============================================================
-- MODULO: Donaciones - Pagos (Pago con PayPal) - Procedures
-- Requiere que la tabla de wms_donaciones_pagos_paypal.tables.sql ya exista.
-- ============================================================

DROP PROCEDURE IF EXISTS wms_donaciones_pago_paypal_insertar;
DROP PROCEDURE IF EXISTS wms_donaciones_pago_paypal_consultar_por_order;
DROP PROCEDURE IF EXISTS wms_donaciones_pago_paypal_consultar_por_folio;
DROP PROCEDURE IF EXISTS wms_donaciones_pago_paypal_actualizar_estatus;
DROP PROCEDURE IF EXISTS wms_donaciones_pago_paypal_eliminar;

DELIMITER $$

-- --------------------------------------------------------
-- Procedure: wms_donaciones_pago_paypal_insertar
-- Da de alta un registro de pago con PayPal, en estatus 'pendiente'. El folio_paypal y el
-- paypal_order_id ya llegan generados desde PHP (Donaciones::valideParms2GenerarPagoPaypal,
-- después de crear la orden en PayPal).
-- --------------------------------------------------------
CREATE PROCEDURE wms_donaciones_pago_paypal_insertar (
  IN p_folio_paypal       VARCHAR(40),
  IN p_fk_proyecto        INT UNSIGNED,
  IN p_fk_paypal_cuenta   INT UNSIGNED,
  IN p_paypal_modo        ENUM('live','test'),
  IN p_donante_nombre     VARCHAR(100),
  IN p_donante_apellidos  VARCHAR(100),
  IN p_donante_correo     VARCHAR(150),
  IN p_donante_telefono   VARCHAR(20),
  IN p_monto              DECIMAL(12,2),
  IN p_moneda             CHAR(3),
  IN p_paypal_order_id    VARCHAR(64)
)
BEGIN
  INSERT INTO wms_donaciones_pagos_paypal (
    folio_paypal, fk_proyecto, fk_paypal_cuenta, paypal_modo,
    donante_nombre, donante_apellidos, donante_correo, donante_telefono,
    monto, moneda, paypal_order_id
  ) VALUES (
    p_folio_paypal, p_fk_proyecto, p_fk_paypal_cuenta, p_paypal_modo,
    p_donante_nombre, p_donante_apellidos, p_donante_correo, p_donante_telefono,
    p_monto, p_moneda, p_paypal_order_id
  );

  SELECT
    id_pago_paypal, folio_paypal, fk_proyecto, fk_paypal_cuenta, paypal_modo,
    donante_nombre, donante_apellidos, donante_correo, donante_telefono,
    monto, moneda, paypal_order_id, paypal_capture_id, paypal_payer_email, paypal_payer_id,
    estatus_pago, fecha_registro, fecha_pago
  FROM wms_donaciones_pagos_paypal
  WHERE id_pago_paypal = LAST_INSERT_ID();
END$$


-- --------------------------------------------------------
-- Procedure: wms_donaciones_pago_paypal_consultar_por_order
-- Trae un registro por su paypal_order_id -- así lo localizan la captura (onApprove) y el
-- webhook (PaypalWebhookEventsHandler).
-- --------------------------------------------------------
CREATE PROCEDURE wms_donaciones_pago_paypal_consultar_por_order (
  IN p_paypal_order_id VARCHAR(64)
)
BEGIN
  SELECT
    id_pago_paypal, folio_paypal, fk_proyecto, fk_paypal_cuenta, paypal_modo,
    donante_nombre, donante_apellidos, donante_correo, donante_telefono,
    monto, moneda, paypal_order_id, paypal_capture_id, paypal_payer_email, paypal_payer_id,
    estatus_pago, fecha_registro, fecha_pago
  FROM wms_donaciones_pagos_paypal
  WHERE paypal_order_id = p_paypal_order_id
    AND status = 1;
END$$


-- --------------------------------------------------------
-- Procedure: wms_donaciones_pago_paypal_consultar_por_folio
-- Trae un registro por su folio público propio (folio_paypal). El webhook lo usa como respaldo
-- cuando un evento de Capture no trae el order_id (custom_id de la orden = folio_paypal).
-- --------------------------------------------------------
CREATE PROCEDURE wms_donaciones_pago_paypal_consultar_por_folio (
  IN p_folio_paypal VARCHAR(40)
)
BEGIN
  SELECT
    id_pago_paypal, folio_paypal, fk_proyecto, fk_paypal_cuenta, paypal_modo,
    donante_nombre, donante_apellidos, donante_correo, donante_telefono,
    monto, moneda, paypal_order_id, paypal_capture_id, paypal_payer_email, paypal_payer_id,
    estatus_pago, fecha_registro, fecha_pago
  FROM wms_donaciones_pagos_paypal
  WHERE folio_paypal = p_folio_paypal
    AND status = 1;
END$$


-- --------------------------------------------------------
-- Procedure: wms_donaciones_pago_paypal_actualizar_estatus
-- Cambia el estatus de un registro (llamado por Donaciones::actualizarEstatusPagoPaypal, desde la
-- captura o desde el webhook). Los datos de la captura/pagador son opcionales: si llegan NULL se
-- conserva lo que ya había (COALESCE). NO toca proyecto_recaudado: se calcula EN VIVO (ver
-- wms_donaciones.procedures.sql).
-- --------------------------------------------------------
CREATE PROCEDURE wms_donaciones_pago_paypal_actualizar_estatus (
  IN p_paypal_order_id    VARCHAR(64),
  IN p_estatus_pago       ENUM('pendiente','pagado','fallido','cancelado'),
  IN p_paypal_capture_id  VARCHAR(64),
  IN p_paypal_payer_email VARCHAR(150),
  IN p_paypal_payer_id    VARCHAR(64)
)
BEGIN
  UPDATE wms_donaciones_pagos_paypal
  SET
    estatus_pago       = p_estatus_pago,
    paypal_capture_id  = COALESCE(p_paypal_capture_id, paypal_capture_id),
    paypal_payer_email = COALESCE(p_paypal_payer_email, paypal_payer_email),
    paypal_payer_id    = COALESCE(p_paypal_payer_id, paypal_payer_id),
    fecha_pago         = CASE WHEN p_estatus_pago = 'pagado' THEN NOW() ELSE fecha_pago END
  WHERE paypal_order_id = p_paypal_order_id
    AND status = 1;

  SELECT
    id_pago_paypal, folio_paypal, fk_proyecto, fk_paypal_cuenta, paypal_modo,
    donante_nombre, donante_apellidos, donante_correo, donante_telefono,
    monto, moneda, paypal_order_id, paypal_capture_id, paypal_payer_email, paypal_payer_id,
    estatus_pago, fecha_registro, fecha_pago
  FROM wms_donaciones_pagos_paypal
  WHERE paypal_order_id = p_paypal_order_id;
END$$


-- --------------------------------------------------------
-- Procedure: wms_donaciones_pago_paypal_eliminar
-- Hard delete de un registro. Uso EXCLUSIVO: rollback cuando una rifa crea la orden en PayPal
-- pero la reserva de numeros de boleto falla a medio carrito (condicion de carrera muy rara, ver
-- Donaciones::reservarBoletosRifa()). La orden en PayPal se queda sin aprobar y expira sola (una
-- orden CREATED nunca cobra nada). NO se usa en el flujo normal.
-- --------------------------------------------------------
CREATE PROCEDURE wms_donaciones_pago_paypal_eliminar (
  IN p_id_pago_paypal INT UNSIGNED
)
BEGIN
  DELETE FROM wms_donaciones_pagos_paypal
  WHERE id_pago_paypal = p_id_pago_paypal;
END$$

DELIMITER ;

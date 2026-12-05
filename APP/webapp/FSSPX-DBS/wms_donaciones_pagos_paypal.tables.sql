-- ============================================================
-- MODULO: Donaciones - Pagos (Pago con PayPal)
-- Archivo ADITIVO: requiere que wms_donaciones_proyectos (ver wms_donaciones.tables.sql) y
-- wms_donaciones_paypal_cuentas (ver wms_donaciones_paypal_cuentas.tables.sql) ya existan.
--
-- Tabla INDEPENDIENTE de wms_donaciones_fichas_pago (QR) y de wms_donaciones_pagos_stripe
-- (tarjeta): mismo criterio de "cada método de pago tiene su propia tabla y su propio folio".
--
-- Flujo (PayPal Orders API v2, intent=CAPTURE):
--   1) El donante da clic en el botón de PayPal (JS SDK) -> createOrder llama a
--      dash.donaciones.pagopaypal.generar.php, que crea la ORDEN en PayPal y deja este registro
--      en 'pendiente' con su paypal_order_id.
--   2) El donante aprueba el pago en la ventana de PayPal -> onApprove llama a
--      dash.donaciones.pagopaypal.capturar.php, que CAPTURA la orden server-side (el cobro real
--      ocurre aquí, no en el navegador) y marca 'pagado' si la captura quedó COMPLETED.
--   3) El webhook de PayPal (PAYMENT.CAPTURE.COMPLETED / DENIED, CHECKOUT.ORDER.APPROVED) es la
--      red de seguridad: si el donante cerró la ventana entre aprobar y capturar, el webhook
--      captura/confirma por su cuenta. Todo el flujo es idempotente.
--
-- fk_paypal_cuenta + paypal_modo se GUARDAN en cada pago (no se vuelven a resolver desde el
-- proyecto al capturar): una orden creada con las credenciales de la cuenta X en modo 'test'
-- solo se puede capturar con esas mismas credenciales -- si mientras tanto el admin reasigna el
-- proyecto a otra cuenta o cambia el modo activo, la captura/webhook siguen usando las correctas.
-- ============================================================

-- --------------------------------------------------------
-- Limpieza previa (permite re-ejecutar este archivo sin errores)
-- OJO: wms_donaciones_rifa_boletos tiene FK hacia esta tabla (fk_pago_paypal) -- en una base de
-- datos ya existente usa _migracion_pagos_paypal.sql en vez de re-ejecutar este archivo.
-- --------------------------------------------------------
DROP TABLE IF EXISTS wms_donaciones_pagos_paypal;

-- --------------------------------------------------------
-- Tabla: wms_donaciones_pagos_paypal
-- Un registro = un intento de pago con PayPal (una Order de PayPal).
-- --------------------------------------------------------
CREATE TABLE wms_donaciones_pagos_paypal (
  id_pago_paypal        INT UNSIGNED  NOT NULL AUTO_INCREMENT,

  -- Folio público propio de este método de pago, generado en PHP como
  -- FP-{fecha}-{hora}-{bloque aleatorio}, ej. FP-20261121-143022-9F3A2B. Viaja a PayPal como
  -- invoice_id + custom_id de la orden (se ve en el Dashboard de PayPal).
  folio_paypal          VARCHAR(40)   NOT NULL,

  fk_proyecto           INT UNSIGNED  NOT NULL,

  -- Cuenta de PayPal (y su entorno) con la que se creó la orden -- ver nota de cabecera.
  fk_paypal_cuenta      INT UNSIGNED  NOT NULL,
  paypal_modo           ENUM('live','test') NOT NULL,

  donante_nombre        VARCHAR(100)  NOT NULL,
  donante_apellidos     VARCHAR(100)  NOT NULL,
  donante_correo        VARCHAR(150)  NOT NULL,
  donante_telefono      VARCHAR(20)   NOT NULL,

  monto                 DECIMAL(12,2) NOT NULL,
  moneda                CHAR(3)       NOT NULL DEFAULT 'usd',

  -- ID de la Order de PayPal. Es la clave con la que la captura y el webhook localizan este
  -- registro (ver wms_donaciones_pago_paypal_consultar_por_order).
  paypal_order_id       VARCHAR(64)   NOT NULL,

  -- ID de la Capture (se llena al capturar): es el "Transaction ID" que ve el admin en PayPal.
  paypal_capture_id     VARCHAR(64)   NULL,

  -- Correo / Payer ID de la cuenta PayPal con la que pagó el donante (puede ser distinto del
  -- correo capturado en el formulario). Solo informativo.
  paypal_payer_email    VARCHAR(150)  NULL,
  paypal_payer_id       VARCHAR(64)   NULL,

  -- 'pendiente' = orden creada (o captura PENDING), todavía sin cobro confirmado.
  -- 'pagado'    = captura COMPLETED (por capturar.php o por PAYMENT.CAPTURE.COMPLETED).
  -- 'fallido'   = captura DECLINED / PAYMENT.CAPTURE.DENIED.
  -- 'cancelado' = el donante cerró/canceló la ventana de PayPal sin aprobar.
  estatus_pago          ENUM('pendiente','pagado','fallido','cancelado') NOT NULL DEFAULT 'pendiente',

  status                TINYINT(1)    NOT NULL DEFAULT 1,
  fecha_registro        DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  fecha_pago            DATETIME      NULL, -- se llena cuando estatus_pago pasa a 'pagado'

  PRIMARY KEY (id_pago_paypal),
  UNIQUE KEY uq_pago_paypal_folio (folio_paypal),
  UNIQUE KEY uq_pago_paypal_order (paypal_order_id),
  KEY idx_pago_paypal_proyecto (fk_proyecto),
  KEY idx_pago_paypal_estatus (estatus_pago),
  KEY idx_pago_paypal_capture (paypal_capture_id),
  CONSTRAINT fk_pago_paypal_proyecto
    FOREIGN KEY (fk_proyecto) REFERENCES wms_donaciones_proyectos (id_proyecto),
  CONSTRAINT fk_pago_paypal_cuenta
    FOREIGN KEY (fk_paypal_cuenta) REFERENCES wms_donaciones_paypal_cuentas (id_cuenta_paypal)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

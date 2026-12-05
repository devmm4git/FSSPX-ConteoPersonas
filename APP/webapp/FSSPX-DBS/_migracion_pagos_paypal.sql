-- ============================================================
-- MIGRACION: Pago con PayPal (capa de ejecución de pagos)
-- Para una base de datos YA EXISTENTE (staging/producción) -- NO borra datos.
-- En una instalación desde cero NO hace falta: basta con ejecutar los .tables.sql/.procedures.sql
-- en orden (wms_donaciones_pagos_paypal.tables.sql ANTES de wms_donaciones_rifa_boletos.tables.sql).
--
-- Requisito previo: wms_donaciones_paypal_cuentas.tables.sql ya aplicado (cuentas PayPal +
-- columna wms_donaciones_proyectos.fk_paypal_cuenta).
--
-- Orden de ejecución:
--   1) Este archivo (tabla de pagos PayPal + columnas nuevas en wms_donaciones_rifa_boletos).
--   2) wms_donaciones_pagos_paypal.procedures.sql
--   3) wms_donaciones_rifa_boletos.procedures.sql   (firma nueva: + p_fk_pago_paypal al final)
--   4) wms_donaciones.procedures.sql                (recaudado + listado incluyen PayPal)
--
-- OJO: los pasos 3) y 4) cambian la firma/columnas de procedures que el PHP ya llama -- súbelos
-- junto con el PHP nuevo (Donaciones.class.php), no antes ni después por separado.
-- ============================================================

SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;

-- 1. Tabla de pagos PayPal (mismo DDL que wms_donaciones_pagos_paypal.tables.sql, sin el DROP)
CREATE TABLE IF NOT EXISTS wms_donaciones_pagos_paypal (
  id_pago_paypal        INT UNSIGNED  NOT NULL AUTO_INCREMENT,
  folio_paypal          VARCHAR(40)   NOT NULL,
  fk_proyecto           INT UNSIGNED  NOT NULL,
  fk_paypal_cuenta      INT UNSIGNED  NOT NULL,
  paypal_modo           ENUM('live','test') NOT NULL,
  donante_nombre        VARCHAR(100)  NOT NULL,
  donante_apellidos     VARCHAR(100)  NOT NULL,
  donante_correo        VARCHAR(150)  NOT NULL,
  donante_telefono      VARCHAR(20)   NOT NULL,
  monto                 DECIMAL(12,2) NOT NULL,
  moneda                CHAR(3)       NOT NULL DEFAULT 'usd',
  paypal_order_id       VARCHAR(64)   NOT NULL,
  paypal_capture_id     VARCHAR(64)   NULL,
  paypal_payer_email    VARCHAR(150)  NULL,
  paypal_payer_id       VARCHAR(64)   NULL,
  estatus_pago          ENUM('pendiente','pagado','fallido','cancelado') NOT NULL DEFAULT 'pendiente',
  status                TINYINT(1)    NOT NULL DEFAULT 1,
  fecha_registro        DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  fecha_pago            DATETIME      NULL,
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

-- 2. Boletos de rifa: PayPal como tercer método de pago posible.
--    El CHECK se quita y se vuelve a crear (MySQL no permite modificarlo en sitio).
ALTER TABLE wms_donaciones_rifa_boletos
  DROP CHECK chk_boleto_metodo_pago;

ALTER TABLE wms_donaciones_rifa_boletos
  MODIFY COLUMN metodo_pago ENUM('qr','stripe','paypal') NOT NULL,
  ADD COLUMN fk_pago_paypal INT UNSIGNED NULL AFTER fk_pago_stripe,
  ADD KEY idx_boleto_paypal (fk_pago_paypal),
  ADD CONSTRAINT fk_rifa_boletos_paypal
    FOREIGN KEY (fk_pago_paypal) REFERENCES wms_donaciones_pagos_paypal (id_pago_paypal) ON DELETE CASCADE,
  ADD CONSTRAINT chk_boleto_metodo_pago CHECK (
    (metodo_pago = 'qr'     AND fk_ficha_pago  IS NOT NULL AND fk_pago_stripe IS NULL AND fk_pago_paypal IS NULL) OR
    (metodo_pago = 'stripe' AND fk_pago_stripe IS NOT NULL AND fk_ficha_pago  IS NULL AND fk_pago_paypal IS NULL) OR
    (metodo_pago = 'paypal' AND fk_pago_paypal IS NOT NULL AND fk_ficha_pago  IS NULL AND fk_pago_stripe IS NULL)
  );

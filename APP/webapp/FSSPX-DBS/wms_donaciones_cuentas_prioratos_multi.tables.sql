-- ============================================================
-- MODULO: Donaciones - Alcance por MÚLTIPLES Prioratos de las cuentas de cobro
-- Archivo ADITIVO que SUSTITUYE el diseño de wms_donaciones_cuentas_alcance_priorato.tables.sql:
-- aquella primera iteración modelaba "1 cuenta -> cuando mucho 1 priorato" con una sola columna
-- fk_priorato. Esta iteración la reemplaza por una relación N a N (1 cuenta puede aplicar a VARIOS
-- prioratos del mismo distrito a la vez, no solo a 1) -- igual de "general" sigue siendo "la
-- cuenta no tiene ningún priorato en su tabla de relación" (0 filas), no un valor NULL.
--
-- Requiere que wms_donaciones_cuentas_alcance_priorato.tables.sql ya se haya ejecutado (para
-- poder quitar limpiamente la columna fk_priorato que agregó).
-- ============================================================

-- --------------------------------------------------------
-- Quitamos el diseño anterior (columna única) de las 3 tablas de cuentas -- se reemplaza por las
-- 3 tablas de relación de abajo. Si alguna cuenta ya tenía un fk_priorato capturado (pruebas),
-- ese valor se pierde aquí y hay que volver a marcarlo desde el nuevo checklist de prioratos del
-- popup correspondiente.
-- --------------------------------------------------------
ALTER TABLE wms_donaciones_stripe_cuentas
  DROP FOREIGN KEY fk_stripe_cuentas_priorato,
  DROP KEY idx_stripe_cuentas_priorato,
  DROP COLUMN fk_priorato;

ALTER TABLE wms_donaciones_paypal_cuentas
  DROP FOREIGN KEY fk_paypal_cuentas_priorato,
  DROP KEY idx_paypal_cuentas_priorato,
  DROP COLUMN fk_priorato;

ALTER TABLE wms_donaciones_cuentas_deposito
  DROP FOREIGN KEY fk_cuentas_deposito_priorato,
  DROP KEY idx_cuentas_deposito_priorato,
  DROP COLUMN fk_priorato;

-- --------------------------------------------------------
-- Tabla: wms_donaciones_stripe_cuenta_prioratos
-- Una fila = "esta cuenta de Stripe SÍ se puede usar para proyectos de este priorato". Una cuenta
-- sin ninguna fila aquí es "general" (disponible para todo el distrito). Mismo patrón de tabla
-- puente que wms_usuario_pantallas/wms_usuario_acciones.
-- --------------------------------------------------------
DROP TABLE IF EXISTS wms_donaciones_stripe_cuenta_prioratos;
CREATE TABLE wms_donaciones_stripe_cuenta_prioratos (
  id_relacion       INT UNSIGNED NOT NULL AUTO_INCREMENT,
  fk_cuenta_stripe  INT UNSIGNED NOT NULL,
  fk_priorato       INT UNSIGNED NOT NULL,
  PRIMARY KEY (id_relacion),
  UNIQUE KEY uq_stripe_cuenta_priorato (fk_cuenta_stripe, fk_priorato),
  CONSTRAINT fk_stripe_cuenta_prioratos_cuenta
    FOREIGN KEY (fk_cuenta_stripe) REFERENCES wms_donaciones_stripe_cuentas (id_cuenta_stripe),
  CONSTRAINT fk_stripe_cuenta_prioratos_priorato
    FOREIGN KEY (fk_priorato) REFERENCES wms_prioratos (id_priorato)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Tabla: wms_donaciones_paypal_cuenta_prioratos
-- --------------------------------------------------------
DROP TABLE IF EXISTS wms_donaciones_paypal_cuenta_prioratos;
CREATE TABLE wms_donaciones_paypal_cuenta_prioratos (
  id_relacion       INT UNSIGNED NOT NULL AUTO_INCREMENT,
  fk_cuenta_paypal  INT UNSIGNED NOT NULL,
  fk_priorato       INT UNSIGNED NOT NULL,
  PRIMARY KEY (id_relacion),
  UNIQUE KEY uq_paypal_cuenta_priorato (fk_cuenta_paypal, fk_priorato),
  CONSTRAINT fk_paypal_cuenta_prioratos_cuenta
    FOREIGN KEY (fk_cuenta_paypal) REFERENCES wms_donaciones_paypal_cuentas (id_cuenta_paypal),
  CONSTRAINT fk_paypal_cuenta_prioratos_priorato
    FOREIGN KEY (fk_priorato) REFERENCES wms_prioratos (id_priorato)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Tabla: wms_donaciones_cuentas_deposito_prioratos
-- A diferencia de las 2 anteriores, no hay un fk_distrito que valide membresía -- cualquier
-- priorato de cualquier distrito puede asociarse (esta tabla de cuentas nunca tuvo fk_distrito).
-- --------------------------------------------------------
DROP TABLE IF EXISTS wms_donaciones_cuentas_deposito_prioratos;
CREATE TABLE wms_donaciones_cuentas_deposito_prioratos (
  id_relacion         INT UNSIGNED NOT NULL AUTO_INCREMENT,
  fk_cuenta_deposito  INT UNSIGNED NOT NULL,
  fk_priorato         INT UNSIGNED NOT NULL,
  PRIMARY KEY (id_relacion),
  UNIQUE KEY uq_deposito_cuenta_priorato (fk_cuenta_deposito, fk_priorato),
  CONSTRAINT fk_deposito_cuenta_prioratos_cuenta
    FOREIGN KEY (fk_cuenta_deposito) REFERENCES wms_donaciones_cuentas_deposito (id_cuenta_deposito),
  CONSTRAINT fk_deposito_cuenta_prioratos_priorato
    FOREIGN KEY (fk_priorato) REFERENCES wms_prioratos (id_priorato)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

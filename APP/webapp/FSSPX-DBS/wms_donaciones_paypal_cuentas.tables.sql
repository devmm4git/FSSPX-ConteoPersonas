-- ============================================================
-- MODULO: Donaciones - Integraciones PayPal (multi-cuenta)
-- Archivo ADITIVO: requiere que wms_donaciones_proyectos (ver wms_donaciones.tables.sql) y, por
-- ende, wms_distritos (ver wms_horarios_misa.tables.sql) ya existan.
--
-- Mismo diseño multi-cuenta que wms_donaciones_stripe_cuentas.tables.sql (una cuenta por
-- distrito/obra/rifa en vez de una sola cuenta global), PERO con el set de credenciales propio de
-- PayPal, que NO es igual al de Stripe:
--   - PayPal no tiene "publishable key" + "secret key": tiene un Client ID (SÍ es seguro exponerlo
--     al frontend, se usa para inicializar el SDK de JS de PayPal) y un Client Secret (ese sí
--     sensible, se usa server-side para pedir el token OAuth2 y crear/capturar órdenes).
--   - PayPal no firma los webhooks con un "signing secret" como Stripe (whsec_...): usa un
--     Webhook ID (que se copia tal cual del dashboard de PayPal) contra el endpoint
--     /v1/notifications/verify-webhook-signature de su API -- el Webhook ID no es un secreto (se
--     ve en claro en el dashboard de PayPal), así que, a diferencia del Client Secret, NO se cifra.
--
-- Cada proyecto (wms_donaciones_proyectos.fk_paypal_cuenta) queda asignado a UNA cuenta; si no
-- tiene ninguna asignada, se usa la cuenta marcada como es_default=1 (mismo criterio que Stripe,
-- ver PaypalCuentas::obtenerCredencialesParaProyecto()).
--
-- Cada cuenta guarda credenciales de AMBOS entornos (Live y Sandbox) para poder probar sin borrar
-- las credenciales reales -- modo_activo decide cual de los dos juegos se usa de verdad al cobrar.
--
-- Cifrado: los client secrets NUNCA se guardan en texto plano -- se cifran con AES-256-CBC (ver
-- PaypalCuentas::encriptar()/desencriptar()) usando la MISMA llave de aplicación que ya usa
-- StripeCuentas (DONACIONES_ENCRYPTION_KEY, ver dash/php/class/stripe/secrets.php) -- no hace
-- falta una llave nueva, el valor cifrado de una tabla nunca se confunde con el de otra.
-- ============================================================

-- --------------------------------------------------------
-- Limpieza previa (permite re-ejecutar este archivo sin errores)
-- --------------------------------------------------------
DROP TABLE IF EXISTS wms_donaciones_paypal_cuentas;

-- --------------------------------------------------------
-- Tabla: wms_donaciones_paypal_cuentas
-- --------------------------------------------------------
CREATE TABLE wms_donaciones_paypal_cuentas (
  id_cuenta_paypal        INT UNSIGNED  NOT NULL AUTO_INCREMENT,

  -- Distrito dueño de la cuenta (mismo criterio que wms_donaciones_stripe_cuentas.fk_distrito).
  fk_distrito             INT UNSIGNED  NOT NULL,

  nombre_cuenta           VARCHAR(150)  NOT NULL,
  descripcion             TEXT          NULL,

  -- Cual de los 2 entornos se usa de verdad al generar una orden para un proyecto asignado a
  -- esta cuenta (ver Donaciones::valideParms2GenerarPagoPaypal(), siguiente capa).
  modo_activo             ENUM('live','test') NOT NULL DEFAULT 'test',

  -- Solo puede haber una cuenta con es_default=1 a la vez (se aplica en el procedure de
  -- insertar/actualizar, igual que en wms_donaciones_stripe_cuentas).
  es_default              TINYINT(1)    NOT NULL DEFAULT 0,

  -- Entorno LIVE (produccion). El Client ID no se cifra (es seguro exponerlo al frontend, igual
  -- que el publishable key de Stripe); el Client Secret si. El Webhook ID tampoco se cifra: no es
  -- un secreto, solo un identificador que se copia del dashboard de PayPal.
  live_client_id              VARCHAR(255) NULL,
  live_client_secret_cifrado  TEXT         NULL,
  live_webhook_id             VARCHAR(255) NULL,

  -- Entorno TEST (sandbox)
  test_client_id              VARCHAR(255) NULL,
  test_client_secret_cifrado  TEXT         NULL,
  test_webhook_id             VARCHAR(255) NULL,

  status                  TINYINT(1)    NOT NULL DEFAULT 1,
  fecha_registro          DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  fecha_actualizacion     DATETIME      NULL ON UPDATE CURRENT_TIMESTAMP,

  PRIMARY KEY (id_cuenta_paypal),
  KEY idx_paypal_cuentas_distrito (fk_distrito),
  CONSTRAINT fk_paypal_cuentas_distrito
    FOREIGN KEY (fk_distrito) REFERENCES wms_distritos (id_distrito)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- fk_paypal_cuenta en wms_donaciones_proyectos -- columna nueva (no existia en
-- wms_donaciones.tables.sql; el toggle habilitar_paypal ya existe ahi, pero hasta ahora no habia
-- ninguna cuenta real que asignarle -- mismo patron aditivo que fk_stripe_cuenta/fk_cuenta_deposito).
-- --------------------------------------------------------
ALTER TABLE wms_donaciones_proyectos
  ADD COLUMN fk_paypal_cuenta INT UNSIGNED NULL,
  ADD KEY idx_proyectos_paypal_cuenta (fk_paypal_cuenta),
  ADD CONSTRAINT fk_proyectos_paypal_cuenta
    FOREIGN KEY (fk_paypal_cuenta) REFERENCES wms_donaciones_paypal_cuentas (id_cuenta_paypal);

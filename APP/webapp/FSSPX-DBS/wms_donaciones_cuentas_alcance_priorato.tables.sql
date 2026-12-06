-- ============================================================
-- MODULO: Donaciones - Alcance por Priorato de las cuentas de cobro
-- Archivo ADITIVO: requiere que wms_donaciones_stripe_cuentas.tables.sql,
-- wms_donaciones_paypal_cuentas.tables.sql, wms_donaciones_cuentas_deposito.tables.sql y
-- wms_horarios_misa.tables.sql (wms_prioratos) ya existan.
--
-- Agrega fk_priorato (NULL = cuenta general, visible para TODO el distrito -- o para TODOS los
-- distritos en el caso de Depósito, que no tiene fk_distrito; NOT NULL = cuenta EXCLUSIVA de ese
-- priorato) a las 3 tablas de cuentas de cobro. Mismo criterio en las 3: nunca se reemplaza el
-- alcance "distrito completo" que ya existía (fk_distrito en Stripe/Paypal, global en Depósito),
-- solo se le agrega un nivel de exclusividad opcional más fino.
-- ============================================================

-- --------------------------------------------------------
-- wms_donaciones_stripe_cuentas
-- --------------------------------------------------------
ALTER TABLE wms_donaciones_stripe_cuentas
  ADD COLUMN fk_priorato INT UNSIGNED NULL AFTER fk_distrito,
  ADD KEY idx_stripe_cuentas_priorato (fk_priorato),
  ADD CONSTRAINT fk_stripe_cuentas_priorato
    FOREIGN KEY (fk_priorato) REFERENCES wms_prioratos (id_priorato);

-- --------------------------------------------------------
-- wms_donaciones_paypal_cuentas
-- --------------------------------------------------------
ALTER TABLE wms_donaciones_paypal_cuentas
  ADD COLUMN fk_priorato INT UNSIGNED NULL AFTER fk_distrito,
  ADD KEY idx_paypal_cuentas_priorato (fk_priorato),
  ADD CONSTRAINT fk_paypal_cuentas_priorato
    FOREIGN KEY (fk_priorato) REFERENCES wms_prioratos (id_priorato);

-- --------------------------------------------------------
-- wms_donaciones_cuentas_deposito
-- A diferencia de las 2 anteriores, esta tabla no tiene fk_distrito (catálogo global) -- el
-- distrito al que pertenece una cuenta priorato-scoped se deriva indirectamente a través de
-- wms_prioratos.fk_distrito, nunca se duplica aquí.
-- --------------------------------------------------------
ALTER TABLE wms_donaciones_cuentas_deposito
  ADD COLUMN fk_priorato INT UNSIGNED NULL AFTER id_cuenta_deposito,
  ADD KEY idx_cuentas_deposito_priorato (fk_priorato),
  ADD CONSTRAINT fk_cuentas_deposito_priorato
    FOREIGN KEY (fk_priorato) REFERENCES wms_prioratos (id_priorato);

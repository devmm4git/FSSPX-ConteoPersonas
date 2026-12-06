-- ============================================================
-- MODULO: Donaciones - Notificaciones por correo de depositos
-- Archivo ADITIVO y seguro de re-correr UNA SOLA VEZ (ALTER, sin DROP/CREATE -- wms_donaciones_proyectos
-- ya tiene datos reales).
--
-- Cada proyecto puede configurar un correo (distinto al del donante) que reciba un aviso INTERNO
-- cada vez que cae un deposito -- independiente del correo de confirmacion que ya recibe el
-- donante (ver Donaciones::enviarCorreoConfirmacionPago()). correo_notificaciones vacio/NULL =
-- nadie se notifica, sin importar los 3 flags.
-- ============================================================

ALTER TABLE wms_donaciones_proyectos
  ADD COLUMN correo_notificaciones VARCHAR(200) NULL AFTER habilitar_libreria,
  ADD COLUMN notificar_stripe      TINYINT(1) NOT NULL DEFAULT 0 AFTER correo_notificaciones,
  ADD COLUMN notificar_paypal      TINYINT(1) NOT NULL DEFAULT 0 AFTER notificar_stripe,
  ADD COLUMN notificar_depositos   TINYINT(1) NOT NULL DEFAULT 0 AFTER notificar_paypal;

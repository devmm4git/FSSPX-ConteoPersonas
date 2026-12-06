-- ============================================================
-- MODULO: Donaciones - Fase 2 (alcance por priorato)
-- Archivo ADITIVO y seguro de re-correr (solo ALTER, sin DROP/CREATE -- wms_donaciones_proyectos
-- ya tiene datos reales, no se toca con un archivo de CREATE TABLE completo).
--
-- Agrega fk_priorato a los proyectos: NULL = proyecto "de todo el distrito" (lo puede crear la
-- Maestra de Distrito sin asignarlo a un priorato en particular); con valor = proyecto de ESE
-- priorato (lo crea su Maestra Priorato, o la Maestra de Distrito eligiendolo).
-- ============================================================

ALTER TABLE wms_donaciones_proyectos
  ADD COLUMN fk_priorato INT UNSIGNED NULL AFTER fk_distrito;

ALTER TABLE wms_donaciones_proyectos
  ADD CONSTRAINT fk_donaciones_proyectos_priorato
    FOREIGN KEY (fk_priorato) REFERENCES wms_prioratos (id_priorato);

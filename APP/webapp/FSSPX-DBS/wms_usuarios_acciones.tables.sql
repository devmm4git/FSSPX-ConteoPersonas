-- ============================================================
-- MODULO: Acciones permitidas por pantalla (permisos a nivel de funcion)
--
-- Capa adicional sobre wms_usuario_pantallas (ver wms_usuarios_roles.tables.sql): una pantalla
-- puede tener "acciones" internas (botones/funciones especificas) que se otorgan o quitan por
-- separado del acceso a la pantalla misma. Ej.: dentro de "Gestion de Donaciones", poder
-- GESTIONAR proyectos (crear/editar/pausar/finalizar) es una accion; poder APROBAR depositos
-- pendientes de validacion es otra -- un usuario puede tener acceso de solo consulta a la pantalla
-- y aun asi tener ninguna, una o ambas acciones.
--
-- Mismo criterio de alcance fijo que las pantallas (ver Usuarios::$PANTALLAS_SOLO_MAESTRA_DISTRITO):
--   maestra_distrito -> todas las acciones de toda pantalla que tenga permitida.
--   maestra_priorato -> todas las acciones, EXCEPTO las de pantallas restringidas a maestra_distrito.
--   usuario          -> "customizable" via wms_usuario_acciones, igual que wms_usuario_pantallas.
-- ============================================================

-- --------------------------------------------------------
-- 1. Catalogo de acciones (una fila por accion, ligada a su pantalla via fk_pantalla)
-- --------------------------------------------------------
DROP TABLE IF EXISTS wms_usuario_acciones;
DROP TABLE IF EXISTS wms_catalogo_acciones;

CREATE TABLE wms_catalogo_acciones (
  id_accion     INT UNSIGNED NOT NULL AUTO_INCREMENT,
  fk_pantalla   INT UNSIGNED NOT NULL,
  accion_clave  VARCHAR(80)  NOT NULL,
  accion_nombre VARCHAR(150) NOT NULL,
  accion_orden  TINYINT UNSIGNED NOT NULL DEFAULT 0,
  status        TINYINT(1) NOT NULL DEFAULT 1,
  PRIMARY KEY (id_accion),
  UNIQUE KEY uq_accion_clave (accion_clave),
  KEY idx_acciones_pantalla (fk_pantalla),
  CONSTRAINT fk_catalogo_acciones_pantalla
    FOREIGN KEY (fk_pantalla) REFERENCES wms_catalogo_pantallas (id_pantalla)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Catalogo inicial: las 2 acciones de "Gestion de Donaciones" pedidas (ver conversacion de diseño).
-- Agregar una accion nueva en el futuro = un INSERT aqui, apuntando al id_pantalla correspondiente.
INSERT INTO wms_catalogo_acciones (fk_pantalla, accion_clave, accion_nombre, accion_orden, status)
SELECT id_pantalla, 'donaciones_gestionar_proyectos', 'Crear / Editar / Pausar / Finalizar Proyectos', 10, 1
FROM wms_catalogo_pantallas WHERE pantalla_clave = 'donaciones';

INSERT INTO wms_catalogo_acciones (fk_pantalla, accion_clave, accion_nombre, accion_orden, status)
SELECT id_pantalla, 'donaciones_aprobar_transferencias', 'Aprobar Depositos Pendientes de Validacion', 20, 1
FROM wms_catalogo_pantallas WHERE pantalla_clave = 'donaciones';


-- --------------------------------------------------------
-- 2. Acciones otorgadas por usuario (mismo patron que wms_usuario_pantallas)
-- --------------------------------------------------------
CREATE TABLE wms_usuario_acciones (
  id_usuario_accion INT UNSIGNED NOT NULL AUTO_INCREMENT,
  fk_user           INT NOT NULL,
  fk_accion         INT UNSIGNED NOT NULL,
  activo            TINYINT(1) NOT NULL DEFAULT 1,
  PRIMARY KEY (id_usuario_accion),
  UNIQUE KEY uq_usuario_accion (fk_user, fk_accion),
  KEY idx_usuario_acciones_user (fk_user),
  CONSTRAINT fk_usuario_acciones_user
    FOREIGN KEY (fk_user) REFERENCES users (pk_user) ON DELETE CASCADE,
  CONSTRAINT fk_usuario_acciones_accion
    FOREIGN KEY (fk_accion) REFERENCES wms_catalogo_acciones (id_accion)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

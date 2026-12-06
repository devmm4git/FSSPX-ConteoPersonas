-- ============================================================
-- MODULO: Acciones permitidas por pantalla -- Procedures
-- Mismo patron que wms_usuarios_roles.procedures.sql para wms_catalogo_pantallas/wms_usuario_pantallas
-- (ver ese archivo para el detalle de cada caso de uso). Siempre seguro de re-ejecutar completo
-- (todo es DROP + CREATE, sin datos propios mas alla del catalogo sembrado en
-- wms_usuarios_acciones.tables.sql).
-- ============================================================

DROP PROCEDURE IF EXISTS wms_catalogo_acciones_listar;
DROP PROCEDURE IF EXISTS wms_usuario_acciones_listar_por_usuario;
DROP PROCEDURE IF EXISTS wms_usuario_acciones_eliminar_por_usuario;
DROP PROCEDURE IF EXISTS wms_usuario_accion_asignar;
DROP PROCEDURE IF EXISTS wms_usuario_acciones_listar_claves_por_usuario;

DELIMITER $$

-- --------------------------------------------------------
-- Procedure: wms_catalogo_acciones_listar
-- Catalogo completo de acciones (con su pantalla_clave), para el popup "Nuevo/Editar Usuario":
-- el frontend filtra por pantalla_clave para mostrar solo el sub-checklist de la pantalla que
-- este marcada en ese momento (ver dash.usuarios.js).
-- --------------------------------------------------------
CREATE PROCEDURE wms_catalogo_acciones_listar ()
BEGIN
  SELECT a.id_accion, a.fk_pantalla, cp.pantalla_clave, a.accion_clave, a.accion_nombre, a.accion_orden
  FROM wms_catalogo_acciones a
  LEFT JOIN wms_catalogo_pantallas cp ON cp.id_pantalla = a.fk_pantalla
  WHERE a.status = 1
  ORDER BY a.accion_orden;
END$$


-- --------------------------------------------------------
-- Procedure: wms_usuario_acciones_listar_por_usuario
-- Acciones asignadas a un usuario (rol "Usuario"), para marcar el sub-checklist al editar.
-- --------------------------------------------------------
CREATE PROCEDURE wms_usuario_acciones_listar_por_usuario (
  IN p_fk_user INT
)
BEGIN
  SELECT fk_accion
  FROM wms_usuario_acciones
  WHERE fk_user = p_fk_user
    AND activo = 1;
END$$


-- --------------------------------------------------------
-- Procedure: wms_usuario_acciones_eliminar_por_usuario
-- Borra TODAS las acciones otorgadas a un usuario -- primer paso al reconciliar el sub-checklist
-- en cada alta/edicion (mismo patron que wms_usuario_pantallas_eliminar_por_usuario).
-- --------------------------------------------------------
CREATE PROCEDURE wms_usuario_acciones_eliminar_por_usuario (
  IN p_fk_user INT
)
BEGIN
  DELETE FROM wms_usuario_acciones WHERE fk_user = p_fk_user;
END$$


-- --------------------------------------------------------
-- Procedure: wms_usuario_accion_asignar
-- Otorga UNA accion a un usuario. El controller la llama una vez por cada accion marcada en el
-- sub-checklist (o por cada fila del catalogo completo, si el rol es maestra_priorato).
-- --------------------------------------------------------
CREATE PROCEDURE wms_usuario_accion_asignar (
  IN p_fk_user   INT,
  IN p_fk_accion INT UNSIGNED
)
BEGIN
  INSERT INTO wms_usuario_acciones (fk_user, fk_accion, activo)
  VALUES (p_fk_user, p_fk_accion, 1);
END$$


-- --------------------------------------------------------
-- Procedure: wms_usuario_acciones_listar_claves_por_usuario
-- Regresa directo el accion_clave (no el id) de las acciones otorgadas a un usuario con rol
-- 'usuario' -- Usuarios::obtenerAccionesPermitidasSesion() la usa para decidir que botones/acciones
-- bloquea cada pantalla/endpoint. Para maestra_distrito/maestra_priorato NO se usa este procedure
-- (tienen acceso fijo, ver Usuarios::obtenerAccionesPermitidasSesion()).
-- --------------------------------------------------------
CREATE PROCEDURE wms_usuario_acciones_listar_claves_por_usuario (
  IN p_fk_user INT
)
BEGIN
  SELECT ca.accion_clave
  FROM wms_usuario_acciones ua
  INNER JOIN wms_catalogo_acciones ca ON ca.id_accion = ua.fk_accion
  WHERE ua.fk_user = p_fk_user
    AND ua.activo = 1
    AND ca.status = 1;
END$$

DELIMITER ;

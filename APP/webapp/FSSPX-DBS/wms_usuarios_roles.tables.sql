-- ============================================================
-- MODULO: Usuarios, Roles y Permisos por Pantalla
--
-- Fase 1 del sistema de roles (ver conversacion de diseño): agrega jerarquia de cuentas sobre la
-- tabla YA EXISTENTE `users` (creada hace tiempo fuera de este repo de SQL versionado -- no se
-- toca con DROP/CREATE aqui, solo con ALTER aditivo y no destructivo).
--
-- IMPORTANTE -- hallazgo al verificar datos reales: la tabla `business` esta MUERTA (vacia en
-- produccion, y la unica fila que tiene en sandbox no corresponde a ningun usuario real). Ningun
-- procedure ni endpoint actual le hace JOIN. En la practica, `users.fk_business` SIEMPRE guardo
-- directamente el id_distrito (ej. fk_business=7 coincide con wms_distritos.id_distrito=7), pese
-- al nombre de la columna. Por eso aqui NO se toca `business` -- la FK nueva se agrega directo
-- entre `users.fk_business` y `wms_distritos.id_distrito`, que es la relacion que YA esta en uso.
--
-- Jerarquia de cuentas:
--   maestra_distrito  -> ve y administra TODOS los prioratos de su distrito (fk_priorato = NULL).
--                        Es la UNICA que puede crear nuevos prioratos y nuevos usuarios.
--   maestra_priorato  -> acceso fijo a todas las pantallas, pero solo vera datos de SU priorato
--                        (fk_priorato obligatorio). No administra cuentas (fase 1).
--   usuario           -> acceso "customizable" (solo las pantallas que le asigno la maestra_distrito
--                        en wms_usuario_pantallas), scoping por priorato igual que maestra_priorato.
--
-- Fase 2 (NO entra aqui): hacer que cada pantalla existente (Donaciones, Horarios de Misa, etc.)
-- filtre de verdad por fk_priorato cuando quien esta en sesion no sea maestra_distrito -- hoy TODAS
-- las pantallas filtran solo por business_id/fk_distrito completo.
-- ============================================================

-- --------------------------------------------------------
-- 1. Relacion REAL entre `users.fk_business` y `wms_distritos` -- hasta ahora sin ninguna FK que
--    lo garantizara (ver nota de arriba: `business` no participa en esto, esta vacia/sin uso).
--
-- `users.fk_business` quedo creada como INT con signo (legacy), mientras que
-- `wms_distritos.id_distrito` es INT UNSIGNED -- MySQL exige que los tipos coincidan exacto para
-- poner una FK (Error 3780 si no se ajusta primero). Es un cambio seguro: fk_business nunca tiene
-- valores negativos.
-- --------------------------------------------------------
ALTER TABLE users
  MODIFY COLUMN fk_business INT UNSIGNED NULL;

ALTER TABLE users
  ADD CONSTRAINT fk_users_distrito
    FOREIGN KEY (fk_business) REFERENCES wms_distritos (id_distrito);


-- --------------------------------------------------------
-- 2. Catalogo de roles (fijo, se siembra una sola vez con las 3 filas de la jerarquia)
-- --------------------------------------------------------
DROP TABLE IF EXISTS wms_usuario_pantallas;
DROP TABLE IF EXISTS wms_catalogo_roles;

CREATE TABLE wms_catalogo_roles (
  id_rol      TINYINT UNSIGNED NOT NULL AUTO_INCREMENT,
  rol_clave   VARCHAR(30)  NOT NULL,
  rol_nombre  VARCHAR(100) NOT NULL,
  -- 'distrito'  = sin restriccion de priorato (ve/administra TODOS los de su distrito).
  -- 'priorato'  = solo ve datos del priorato asignado (users.fk_priorato).
  alcance     ENUM('distrito','priorato') NOT NULL,
  status      TINYINT(1) NOT NULL DEFAULT 1,
  PRIMARY KEY (id_rol),
  UNIQUE KEY uq_rol_clave (rol_clave)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT INTO wms_catalogo_roles (rol_clave, rol_nombre, alcance) VALUES
  ('maestra_distrito', 'Maestra',           'distrito'), -- id_rol 1
  ('maestra_priorato', 'Maestra Priorato',  'priorato'), -- id_rol 2
  ('usuario',          'Usuario',           'priorato'); -- id_rol 3


-- --------------------------------------------------------
-- 3. Catalogo de pantallas del Dashboard (para el checklist de permisos del rol "Usuario")
-- --------------------------------------------------------
DROP TABLE IF EXISTS wms_catalogo_pantallas;

CREATE TABLE wms_catalogo_pantallas (
  id_pantalla      INT UNSIGNED NOT NULL AUTO_INCREMENT,
  pantalla_clave   VARCHAR(80)  NOT NULL,
  pantalla_nombre  VARCHAR(150) NOT NULL,
  pantalla_orden   TINYINT UNSIGNED NOT NULL DEFAULT 0,
  status           TINYINT(1) NOT NULL DEFAULT 1,
  PRIMARY KEY (id_pantalla),
  UNIQUE KEY uq_pantalla_clave (pantalla_clave)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Catalogo inicial -- coincide 1 a 1 con las pantallas que hoy existen en el menu izquierdo
-- (main.leftbar.php). Agregar una pantalla nueva en el futuro = un solo INSERT aqui.
-- 'horarios_misa' entra INACTIVA (status=0): esa pantalla sigue sin selector real todavia (sin
-- enlace en el menu, hardcode via querystring) -- no tiene caso ofrecerla para asignar permisos
-- hasta que este lista. Reactivar: UPDATE wms_catalogo_pantallas SET status=1 WHERE pantalla_clave='horarios_misa'.
INSERT INTO wms_catalogo_pantallas (pantalla_clave, pantalla_nombre, pantalla_orden, status) VALUES
  ('horarios_misa',           'Horarios de Misa',          10, 0),
  ('donaciones',              'Gestión de Donaciones',     20, 1),
  ('donaciones_stripe',       'Integraciones Stripe',      30, 1),
  ('donaciones_cuentas_deposito', 'Cuentas de Depósito',   40, 1),
  ('donaciones_paypal',       'Integración PayPal',        50, 1);


-- --------------------------------------------------------
-- 4. Permisos por pantalla, por usuario (el "customizable" del rol "Usuario"). Para roles
--    maestra_distrito/maestra_priorato se insertan filas para TODAS las pantallas al crear la
--    cuenta (sin caso especial en el codigo: toda pantalla consulta esta misma tabla sin importar
--    el rol de quien esta en sesion).
-- --------------------------------------------------------
CREATE TABLE wms_usuario_pantallas (
  id_usuario_pantalla INT UNSIGNED NOT NULL AUTO_INCREMENT,
  fk_user             INT NOT NULL,
  fk_pantalla         INT UNSIGNED NOT NULL,
  activo              TINYINT(1) NOT NULL DEFAULT 1,
  PRIMARY KEY (id_usuario_pantalla),
  UNIQUE KEY uq_usuario_pantalla (fk_user, fk_pantalla),
  KEY idx_usuario_pantallas_user (fk_user),
  CONSTRAINT fk_usuario_pantallas_user
    FOREIGN KEY (fk_user) REFERENCES users (pk_user) ON DELETE CASCADE,
  CONSTRAINT fk_usuario_pantallas_pantalla
    FOREIGN KEY (fk_pantalla) REFERENCES wms_catalogo_pantallas (id_pantalla)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;


-- --------------------------------------------------------
-- 5. Columnas nuevas en `users` -- todas NULLABLE (no rompe las cuentas ya existentes; sus
--    fk_rol/fk_priorato se llenan con un UPDATE manual aparte, una sola vez, ver instrucciones de
--    despliegue).
-- --------------------------------------------------------
ALTER TABLE users
  -- fk_rol es TINYINT UNSIGNED (no INT) para coincidir EXACTO con wms_catalogo_roles.id_rol --
  -- MySQL exige que ambos lados de una FK tengan el mismo tipo Y el mismo tamaño (Error 3780 si no).
  ADD COLUMN fk_rol TINYINT UNSIGNED NULL AFTER fk_business,
  ADD COLUMN fk_priorato INT UNSIGNED NULL AFTER fk_rol,
  ADD COLUMN fk_creado_por INT NULL AFTER fk_priorato;

ALTER TABLE users
  ADD CONSTRAINT fk_users_rol FOREIGN KEY (fk_rol) REFERENCES wms_catalogo_roles (id_rol),
  ADD CONSTRAINT fk_users_priorato FOREIGN KEY (fk_priorato) REFERENCES wms_prioratos (id_priorato),
  ADD CONSTRAINT fk_users_creado_por FOREIGN KEY (fk_creado_por) REFERENCES users (pk_user);

-- Backfill manual (una sola vez): tus cuentas Maestra ya existentes (las que diste de alta con
-- newaccount.php) quedan con fk_rol EN NULL hasta que corras esto -- AJUSTA el pk_user de cada una:
--   UPDATE users SET fk_rol = 1 WHERE pk_user IN (<id de cada cuenta Maestra ya existente>);

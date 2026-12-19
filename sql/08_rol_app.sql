-- =====================================================================
-- Proyecto integrador · Lácteos del Valle S.A.S.
-- Equipo: Sebastián Salazar y Luis Fernando Caicedo
-- 08_rol_app.sql · Usuario del prototipo con permisos mínimos
-- Motor: PostgreSQL 16
-- =====================================================================
-- El prototipo no entra como "postgres": usa el rol app_lacteos, que
-- solo puede leer el esquema y registrar recepciones y despachos.
-- No puede borrar, actualizar ni cambiar la estructura (RNF-07).
--
-- Se ejecuta con psql, que pasa la contraseña como variable:
--   psql -U postgres -d lacteos -v clave='LA_CLAVE' -f sql/08_rol_app.sql
-- (prototipo/configurar.ps1 lo hace y pide la clave sin mostrarla).
-- Hay que volver a correrlo después de montar_bd, porque montar_bd
-- borra y recrea la base, y con ella los permisos.
-- =====================================================================

SELECT 'CREATE ROLE app_lacteos LOGIN'
WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'app_lacteos')
\gexec

ALTER ROLE app_lacteos PASSWORD :'clave';

GRANT CONNECT ON DATABASE lacteos TO app_lacteos;
GRANT USAGE   ON SCHEMA lacteos   TO app_lacteos;

-- Lectura de tablas y vistas (consultas de trazabilidad y controles)
GRANT SELECT ON ALL TABLES IN SCHEMA lacteos TO app_lacteos;

-- Escritura solo donde el prototipo registra datos
GRANT INSERT ON lacteos.recepcion, lacteos.pedido, lacteos.detalle_pedido TO app_lacteos;

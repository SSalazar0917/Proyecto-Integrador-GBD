-- =====================================================================
-- Proyecto integrador · Lácteos del Valle S.A.S.
-- Equipo: Sebastián Salazar y Luis Fernando Caicedo
-- 05_prueba_rendimiento.sql · Volumen sintético y planes de ejecución
-- Motor: PostgreSQL 16
-- =====================================================================
-- Correr después de 01 a 04, en una base de PRUEBA. Genera unos dos años
-- de operación inventada para ver con EXPLAIN ANALYZE si los índices de
-- 02_indices.sql se usan en las consultas de trazabilidad.
-- Resultados obtenidos: docs/diseno-fisico.md, sección 6.
-- =====================================================================

SET search_path TO lacteos;
SELECT setseed(0.42);

-- 10 centros, cada uno con 2 rutas y 3 tanques
INSERT INTO centro_acopio (nombre, municipio)
SELECT 'Centro sintético ' || g, 'Municipio ' || g FROM generate_series(1, 10) g;

INSERT INTO ruta (id_centro, nombre)
SELECT c.id_centro, 'Ruta ' || r
FROM centro_acopio c CROSS JOIN generate_series(1, 2) r
WHERE c.nombre LIKE 'Centro sintético%';

INSERT INTO tanque (id_centro, capacidad_litros)
SELECT c.id_centro, 5000
FROM centro_acopio c CROSS JOIN generate_series(1, 3)
WHERE c.nombre LIKE 'Centro sintético%';

-- 500 productores y 800 fincas
INSERT INTO productor (documento, nombre)
SELECT 'S' || g, 'Productor sintético ' || g FROM generate_series(1, 500) g;

INSERT INTO finca (id_productor, nombre, municipio)
SELECT (SELECT min(id_productor) FROM productor WHERE documento LIKE 'S%') + (g % 500),
       'Finca sintética ' || g, 'Municipio ' || (g % 10 + 1)
FROM generate_series(1, 800) g;

-- 10 recepciones por tanque y por día durante 730 días (unas 219.000)
CREATE TEMP TABLE t_tanque AS
SELECT t.id_tanque, t.id_centro,
       (SELECT min(r.id_ruta) FROM ruta r WHERE r.id_centro = t.id_centro) AS id_ruta
FROM tanque t JOIN centro_acopio c ON c.id_centro = t.id_centro
WHERE c.nombre LIKE 'Centro sintético%';

INSERT INTO recepcion (id_finca, id_tanque, id_ruta, fecha_hora_recepcion, litros, temp_llegada)
SELECT (SELECT min(id_finca) FROM finca WHERE nombre LIKE 'Finca sintética%') + floor(random() * 800)::int,
       t.id_tanque, t.id_ruta,
       (DATE '2025-01-01' + d) + time '05:00' + (n * interval '20 minutes'),
       round((200 + random() * 600)::numeric, 1),
       round((2 + random() * 4)::numeric, 1)
FROM t_tanque t
CROSS JOIN generate_series(0, 729) d
CROSS JOIN generate_series(1, 10) n;

-- Una prueba de grasa por recepción, todas aprobadas
INSERT INTO prueba_calidad (id_recepcion, id_tipo_prueba, valor, aprobada)
SELECT r.id_recepcion, 1, round((3 + random())::numeric, 2), TRUE
FROM recepcion r
WHERE NOT EXISTS (SELECT 1 FROM prueba_calidad p WHERE p.id_recepcion = r.id_recepcion);

-- 20 lotes por día, cada uno con leche de un tanque de ese día
INSERT INTO lote_produccion (id_producto, fecha_produccion, cantidad, fecha_vencimiento)
SELECT 1 + (n % 3), DATE '2025-01-02' + d, 1000, DATE '2025-01-02' + d + 15
FROM generate_series(0, 729) d CROSS JOIN generate_series(1, 20) n
ORDER BY d, n;   -- los id de un mismo día quedan seguidos

INSERT INTO lote_origen (id_lote, id_tanque, fecha_recepcion, litros_usados)
SELECT l.id_lote,
       (SELECT min(id_tanque) FROM t_tanque) + (l.id_lote % 30),
       l.fecha_produccion - 1,
       500
FROM lote_produccion l
WHERE l.fecha_produccion BETWEEN DATE '2025-01-02' AND DATE '2026-12-31'
  AND NOT EXISTS (SELECT 1 FROM lote_origen o WHERE o.id_lote = l.id_lote);

-- 300 clientes, 50 pedidos por día y 3 lotes por pedido
INSERT INTO cliente (nit, nombre, ciudad, tipo)
SELECT 'S' || g, 'Cliente sintético ' || g, 'Ciudad ' || (g % 20),
       CASE WHEN g % 4 = 0 THEN 'institucional' ELSE 'supermercado' END
FROM generate_series(1, 300) g;

INSERT INTO pedido (id_cliente, fecha, estado)
SELECT (SELECT min(id_cliente) FROM cliente WHERE nit LIKE 'S%') + floor(random() * 300)::int,
       DATE '2025-01-03' + d, 'entregado'
FROM generate_series(0, 729) d CROSS JOIN generate_series(1, 50) n
ORDER BY d, n;

INSERT INTO detalle_pedido (id_pedido, id_lote, cantidad, precio_unitario)
SELECT DISTINCT ON (p.id_pedido, l.id_lote) p.id_pedido, l.id_lote, 20, 4000
FROM pedido p
CROSS JOIN generate_series(1, 3) k
JOIN lote_produccion l
  ON l.fecha_produccion = p.fecha - 1
 AND l.cantidad = 1000
 AND l.id_lote = (SELECT min(id_lote) FROM lote_produccion x
                  WHERE x.fecha_produccion = p.fecha - 1 AND x.cantidad = 1000)
               + ((p.id_pedido * 7 + k * 3) % 20)
WHERE p.id_cliente IN (SELECT id_cliente FROM cliente WHERE nit LIKE 'S%');

ANALYZE;

-- ---------------------------------------------------------------------
-- Planes de ejecución
-- ---------------------------------------------------------------------

\echo '=== Volumen generado ==='
SELECT 'recepcion' AS tabla, count(*) FROM recepcion
UNION ALL SELECT 'lote_produccion', count(*) FROM lote_produccion
UNION ALL SELECT 'lote_origen', count(*) FROM lote_origen
UNION ALL SELECT 'pedido', count(*) FROM pedido
UNION ALL SELECT 'detalle_pedido', count(*) FROM detalle_pedido;

\echo '=== 1. Trazabilidad hacia adelante (lote -> clientes), CON índices ==='
EXPLAIN (ANALYZE, COSTS OFF, SUMMARY ON)
SELECT * FROM v_trazabilidad_lote_cliente WHERE id_lote = 5000;

\echo '=== 2. Trazabilidad hacia atrás (lote -> recepciones -> productores), CON índices ==='
EXPLAIN (ANALYZE, COSTS OFF, SUMMARY ON)
SELECT * FROM v_origen_lote WHERE id_lote = 5000;

\echo '=== 3 y 4. Las mismas consultas SIN los índices (se quitan dentro de una transacción) ==='
BEGIN;
DROP INDEX ix_detalle_pedido_lote;
DROP INDEX ix_pedido_cliente;
DROP INDEX ix_recepcion_tanque_fecha;
EXPLAIN (ANALYZE, COSTS OFF, SUMMARY ON)
SELECT * FROM v_trazabilidad_lote_cliente WHERE id_lote = 5000;
EXPLAIN (ANALYZE, COSTS OFF, SUMMARY ON)
SELECT * FROM v_origen_lote WHERE id_lote = 5000;
ROLLBACK;

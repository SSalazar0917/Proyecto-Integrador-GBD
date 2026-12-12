-- =====================================================================
-- Proyecto integrador · Lácteos del Valle S.A.S.
-- Equipo: Sebastián Salazar y Luis Fernando Caicedo
-- 03_vistas.sql · Vistas de trazabilidad y de control de calidad
-- Motor: PostgreSQL 16
-- =====================================================================
-- Las vistas guardan la definición de la consulta, no los datos: cada vez
-- que se consultan, leen las tablas. Por eso no rompen la normalización.
-- =====================================================================

SET search_path TO lacteos;

-- ---------------------------------------------------------------------
-- Trazabilidad
-- ---------------------------------------------------------------------

-- Hacia adelante: qué clientes recibieron cada lote.
CREATE VIEW v_trazabilidad_lote_cliente AS
SELECT l.id_lote,
       pr.nombre        AS producto,
       pr.presentacion,
       l.fecha_produccion,
       p.id_pedido,
       p.fecha          AS fecha_pedido,
       p.estado,
       c.nit,
       c.nombre         AS cliente,
       c.ciudad,
       d.cantidad
FROM lote_produccion l
JOIN producto        pr ON pr.id_producto = l.id_producto
JOIN detalle_pedido  d  ON d.id_lote      = l.id_lote
JOIN pedido          p  ON p.id_pedido    = d.id_pedido
JOIN cliente         c  ON c.id_cliente   = p.id_cliente;
COMMENT ON VIEW v_trazabilidad_lote_cliente IS 'Trazabilidad hacia adelante: lote → pedido → cliente.';

-- Hacia atrás: de qué tanques, recepciones, fincas y productores viene cada lote.
CREATE VIEW v_origen_lote AS
SELECT o.id_lote,
       o.id_tanque,
       o.fecha_recepcion,
       o.litros_usados,
       r.id_recepcion,
       r.fecha_hora_recepcion,
       r.litros         AS litros_recibidos,
       r.temp_llegada,
       f.nombre         AS finca,
       f.municipio,
       pd.documento     AS documento_productor,
       pd.nombre        AS productor
FROM lote_origen o
JOIN recepcion r  ON r.id_tanque = o.id_tanque
                 -- el día de recepción se interpreta en hora de Colombia
                 AND r.fecha_hora_recepcion >= (o.fecha_recepcion::timestamp       AT TIME ZONE 'America/Bogota')
                 AND r.fecha_hora_recepcion <  ((o.fecha_recepcion + 1)::timestamp AT TIME ZONE 'America/Bogota')
JOIN finca     f  ON f.id_finca     = r.id_finca
JOIN productor pd ON pd.id_productor = f.id_productor;
COMMENT ON VIEW v_origen_lote IS 'Trazabilidad hacia atrás: lote → tanque y fecha → recepciones → finca → productor.';

-- ---------------------------------------------------------------------
-- Control de calidad (docs/calidad.md). Si devuelven filas, hay un problema.
-- ---------------------------------------------------------------------

CREATE VIEW v_control_recepcion_sin_prueba AS
SELECT r.id_recepcion, r.id_tanque, r.fecha_hora_recepcion
FROM recepcion r
WHERE NOT EXISTS (SELECT 1 FROM prueba_calidad p WHERE p.id_recepcion = r.id_recepcion);
COMMENT ON VIEW v_control_recepcion_sin_prueba IS 'Completitud: recepciones que no tienen ninguna prueba de calidad.';

CREATE VIEW v_control_lote_sin_origen AS
SELECT l.id_lote, l.id_producto, l.fecha_produccion
FROM lote_produccion l
WHERE NOT EXISTS (SELECT 1 FROM lote_origen o WHERE o.id_lote = l.id_lote);
COMMENT ON VIEW v_control_lote_sin_origen IS 'Completitud: lotes sin origen registrado; rompen la trazabilidad.';

CREATE VIEW v_control_consumo_tanque AS
WITH usados AS (
    SELECT id_tanque, fecha_recepcion, SUM(litros_usados) AS litros_usados
    FROM lote_origen
    GROUP BY id_tanque, fecha_recepcion
),
recibidos AS (
    SELECT id_tanque, (fecha_hora_recepcion AT TIME ZONE 'America/Bogota')::date AS fecha,
           SUM(litros) AS litros_recibidos
    FROM recepcion
    GROUP BY 1, 2
)
SELECT u.id_tanque, u.fecha_recepcion, u.litros_usados,
       COALESCE(r.litros_recibidos, 0) AS litros_recibidos
FROM usados u
LEFT JOIN recibidos r ON r.id_tanque = u.id_tanque AND r.fecha = u.fecha_recepcion
WHERE u.litros_usados > COALESCE(r.litros_recibidos, 0);
COMMENT ON VIEW v_control_consumo_tanque IS 'Consistencia: tanques y fechas donde los lotes usaron más leche de la recibida.';

CREATE VIEW v_control_lote_despachado_sin_aprobacion AS
SELECT DISTINCT d.id_lote, ol.id_recepcion
FROM detalle_pedido d
JOIN v_origen_lote ol ON ol.id_lote = d.id_lote
WHERE NOT EXISTS (SELECT 1 FROM prueba_calidad p
                  WHERE p.id_recepcion = ol.id_recepcion)
   OR EXISTS     (SELECT 1 FROM prueba_calidad p
                  WHERE p.id_recepcion = ol.id_recepcion AND NOT p.aprobada);
COMMENT ON VIEW v_control_lote_despachado_sin_aprobacion IS 'Regla RN-09: lotes despachados con leche de una recepción sin pruebas o con alguna prueba no aprobada.';

CREATE VIEW v_control_prueba_fuera_de_limite AS
SELECT p.id_prueba, p.id_recepcion, t.nombre AS prueba, p.valor,
       t.limite_minimo, t.limite_maximo, p.aprobada
FROM prueba_calidad p
JOIN tipo_prueba t ON t.id_tipo_prueba = p.id_tipo_prueba
WHERE p.aprobada
  AND (p.valor < t.limite_minimo OR p.valor > t.limite_maximo);
COMMENT ON VIEW v_control_prueba_fuera_de_limite IS 'Exactitud: pruebas marcadas como aprobadas cuyo valor está fuera de los límites de la norma.';

CREATE VIEW v_control_recepcion_caliente AS
SELECT r.id_recepcion, r.id_tanque, r.fecha_hora_recepcion, r.temp_llegada
FROM recepcion r
WHERE r.temp_llegada > 4;
COMMENT ON VIEW v_control_recepcion_caliente IS 'Alerta: leche recibida por encima de 4 °C, la temperatura de enfriamiento recomendada.';

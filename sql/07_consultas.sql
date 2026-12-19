-- =====================================================================
-- Proyecto integrador · Lácteos del Valle S.A.S.
-- Equipo: Sebastián Salazar y Luis Fernando Caicedo
-- 07_consultas.sql · Consultas de trazabilidad e indicadores (RF-10 a RF-13)
-- Motor: PostgreSQL 16
-- =====================================================================
-- Cómo usarlo en pgAdmin: abre este archivo en la Query Tool de la base
-- "lacteos", selecciona UNA consulta (desde su comentario hasta el punto
-- y coma) y pulsa F5. Si ejecutas todo el archivo, pgAdmin solo muestra
-- el resultado de la última consulta.
-- Las consultas no modifican datos. Donde dice "PARÁMETRO", cambia el
-- valor (lote, recepción o días) y vuelve a ejecutar.
-- =====================================================================

SET search_path TO lacteos;

-- ---------------------------------------------------------------------
-- C1 · RF-10 · Trazabilidad hacia adelante
-- ¿Qué clientes recibieron productos del lote X?
-- ---------------------------------------------------------------------
SELECT t.id_lote,
       t.producto,
       t.nit,
       t.cliente,
       t.ciudad,
       COUNT(*)                 AS pedidos,
       SUM(t.cantidad)          AS unidades,
       STRING_AGG(t.estado, ', ' ORDER BY t.id_pedido) AS estados_pedido
FROM v_trazabilidad_lote_cliente t
WHERE t.id_lote = 1                                   -- PARÁMETRO: lote
GROUP BY t.id_lote, t.producto, t.nit, t.cliente, t.ciudad
ORDER BY unidades DESC;

-- ---------------------------------------------------------------------
-- C2 · RF-11 · Trazabilidad hacia atrás
-- ¿De qué tanques, fincas y productores viene el lote X, y pasó calidad?
-- Una recepción cuenta como aprobada solo si pasa TODAS sus pruebas
-- (corrección de RN-09 del 12-dic, docs/calidad.md).
-- ---------------------------------------------------------------------
SELECT o.id_lote,
       o.id_tanque,
       o.fecha_recepcion,
       o.id_recepcion,
       o.finca,
       o.municipio,
       o.productor,
       o.litros_recibidos,
       o.temp_llegada,
       CASE
           WHEN NOT EXISTS (SELECT 1 FROM prueba_calidad p WHERE p.id_recepcion = o.id_recepcion)
               THEN 'sin pruebas'
           WHEN bool_and(pc.aprobada) THEN 'aprobada'
           ELSE 'rechazada'
       END AS calidad
FROM v_origen_lote o
LEFT JOIN prueba_calidad pc ON pc.id_recepcion = o.id_recepcion
WHERE o.id_lote = 1                                   -- PARÁMETRO: lote
GROUP BY o.id_lote, o.id_tanque, o.fecha_recepcion, o.id_recepcion, o.finca,
         o.municipio, o.productor, o.litros_recibidos, o.temp_llegada
ORDER BY o.id_tanque, o.id_recepcion;

-- ---------------------------------------------------------------------
-- C3 · RF-12 · Llave de cruce con la base NoSQL de sensores
-- La temperatura de almacenamiento NO está en esta base: sale de las
-- lecturas de los tanques en MongoDB. Esta consulta entrega, para el
-- lote X, cada (Lote, Tanque, Fecha) y la ventana de ese día en hora de
-- Colombia, expresada en UTC, que es como se filtran las lecturas.
-- ---------------------------------------------------------------------
SELECT o.id_lote,
       o.id_tanque,
       o.fecha_recepcion,
       o.litros_usados,
       (o.fecha_recepcion::timestamp       AT TIME ZONE 'America/Bogota') AS desde_utc,
       ((o.fecha_recepcion + 1)::timestamp AT TIME ZONE 'America/Bogota') AS hasta_utc
FROM lote_origen o
WHERE o.id_lote = 1                                   -- PARÁMETRO: lote
ORDER BY o.id_tanque, o.fecha_recepcion;

-- ---------------------------------------------------------------------
-- C4 · Pregunta guía, parte relacional, en una sola fila
-- Clientes que recibieron el lote X, de qué tanques y días salió su leche
-- y a qué temperatura LLEGÓ (la de almacenamiento se completa con MongoDB).
-- ---------------------------------------------------------------------
SELECT l.id_lote,
       pr.nombre AS producto,
       (SELECT STRING_AGG(DISTINCT t.cliente, ', ')
          FROM v_trazabilidad_lote_cliente t
         WHERE t.id_lote = l.id_lote)                                  AS clientes,
       (SELECT STRING_AGG('tanque ' || o.id_tanque || ' (' || o.fecha_recepcion || ')', ', '
                          ORDER BY o.id_tanque, o.fecha_recepcion)
          FROM lote_origen o
         WHERE o.id_lote = l.id_lote)                                  AS origen,
       (SELECT MIN(v.temp_llegada) FROM v_origen_lote v WHERE v.id_lote = l.id_lote) AS temp_llegada_min,
       (SELECT MAX(v.temp_llegada) FROM v_origen_lote v WHERE v.id_lote = l.id_lote) AS temp_llegada_max
FROM lote_produccion l
JOIN producto pr ON pr.id_producto = l.id_producto
WHERE l.id_lote = 1;                                  -- PARÁMETRO: lote

-- ---------------------------------------------------------------------
-- C5 · Retiro de producto
-- Si una recepción sale mala después, ¿qué lotes usaron la leche de su
-- tanque ese día y a qué clientes llegaron? (apoya ix_lote_origen_tanque_fecha)
-- ---------------------------------------------------------------------
WITH rec AS (
    SELECT id_tanque,
           (fecha_hora_recepcion AT TIME ZONE 'America/Bogota')::date AS fecha
    FROM recepcion
    WHERE id_recepcion = 1                            -- PARÁMETRO: recepción
)
SELECT o.id_lote,
       o.id_tanque,
       o.fecha_recepcion,
       t.cliente,
       t.ciudad,
       SUM(t.cantidad) AS unidades
FROM rec
JOIN lote_origen o ON o.id_tanque = rec.id_tanque AND o.fecha_recepcion = rec.fecha
LEFT JOIN v_trazabilidad_lote_cliente t ON t.id_lote = o.id_lote
GROUP BY o.id_lote, o.id_tanque, o.fecha_recepcion, t.cliente, t.ciudad
ORDER BY o.id_lote, t.cliente;

-- ---------------------------------------------------------------------
-- C6 · RF-13 · Indicador de calidad
-- Porcentaje de recepciones aprobadas (todas sus pruebas) por centro y mes.
-- ---------------------------------------------------------------------
WITH estado AS (
    SELECT r.id_recepcion,
           t.id_centro,
           date_trunc('month', r.fecha_hora_recepcion AT TIME ZONE 'America/Bogota')::date AS mes,
           r.litros,
           COALESCE(bool_and(p.aprobada), false) AS aprobada  -- sin pruebas = no aprobada
    FROM recepcion r
    JOIN tanque t ON t.id_tanque = r.id_tanque
    LEFT JOIN prueba_calidad p ON p.id_recepcion = r.id_recepcion
    GROUP BY r.id_recepcion, t.id_centro, mes, r.litros
)
SELECT c.nombre                                    AS centro,
       e.mes,
       COUNT(*)                                    AS recepciones,
       COUNT(*) FILTER (WHERE e.aprobada)          AS aprobadas,
       ROUND(100.0 * COUNT(*) FILTER (WHERE e.aprobada) / COUNT(*), 1) AS pct_aprobadas,
       SUM(e.litros)                               AS litros_recibidos
FROM estado e
JOIN centro_acopio c ON c.id_centro = e.id_centro
GROUP BY c.nombre, e.mes
ORDER BY e.mes, c.nombre;

-- ---------------------------------------------------------------------
-- C7 · RF-13 · Indicador de rendimiento
-- Unidades producidas por cada 100 litros de leche usados, por producto.
-- ---------------------------------------------------------------------
WITH litros AS (
    SELECT id_lote, SUM(litros_usados) AS litros_usados
    FROM lote_origen
    GROUP BY id_lote
)
SELECT pr.nombre,
       pr.presentacion,
       COUNT(*)                     AS lotes,
       SUM(l.cantidad)              AS unidades,
       SUM(li.litros_usados)        AS litros_usados,
       ROUND(100 * SUM(l.cantidad) / NULLIF(SUM(li.litros_usados), 0), 1) AS unidades_por_100_litros
FROM lote_produccion l
JOIN producto pr ON pr.id_producto = l.id_producto
LEFT JOIN litros li ON li.id_lote = l.id_lote
GROUP BY pr.nombre, pr.presentacion
ORDER BY pr.nombre, pr.presentacion;

-- ---------------------------------------------------------------------
-- C8 · RF-13 · Indicador de ventas
-- Unidades y valor vendidos por mes y producto (sin pedidos cancelados).
-- ---------------------------------------------------------------------
SELECT date_trunc('month', p.fecha)::date        AS mes,
       pr.nombre                                 AS producto,
       pr.presentacion,
       SUM(d.cantidad)                           AS unidades,
       SUM(d.cantidad * d.precio_unitario)       AS valor_cop
FROM pedido p
JOIN detalle_pedido  d  ON d.id_pedido   = p.id_pedido
JOIN lote_produccion l  ON l.id_lote     = d.id_lote
JOIN producto        pr ON pr.id_producto = l.id_producto
WHERE p.estado <> 'cancelado'
GROUP BY mes, pr.nombre, pr.presentacion
ORDER BY mes, valor_cop DESC;

-- ---------------------------------------------------------------------
-- C9 · RN-13 · Lotes vencidos o por vencer con existencias
-- No se despacha un lote vencido. El horizonte de 7 días es un supuesto
-- del equipo; la empresa no lo ha definido.
-- ---------------------------------------------------------------------
SELECT l.id_lote,
       pr.nombre AS producto,
       l.fecha_vencimiento,
       l.fecha_vencimiento - CURRENT_DATE AS dias_restantes,
       b.nombre  AS bodega,
       i.cantidad_disponible
FROM lote_produccion l
JOIN producto   pr ON pr.id_producto = l.id_producto
JOIN inventario i  ON i.id_lote      = l.id_lote
JOIN bodega     b  ON b.id_bodega    = i.id_bodega
WHERE i.cantidad_disponible > 0
  AND l.fecha_vencimiento <= CURRENT_DATE + 7         -- PARÁMETRO: días
ORDER BY l.fecha_vencimiento, l.id_lote;

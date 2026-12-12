-- =====================================================================
-- Proyecto integrador · Lácteos del Valle S.A.S.
-- Equipo: Sebastián Salazar y Luis Fernando Caicedo
-- 02_indices.sql · Índices según los patrones de acceso
-- Motor: PostgreSQL 16
-- =====================================================================
-- PostgreSQL crea un índice B-tree por cada PRIMARY KEY y UNIQUE, pero
-- NO indexa las llaves foráneas. Aquí se agregan solo los índices que
-- apoyan consultas frecuentes o críticas (ver docs/diseno-fisico.md).
-- Todos son B-tree: sirven para igualdad, rangos y ordenamiento.
-- =====================================================================

SET search_path TO lacteos;

-- Trazabilidad hacia adelante: ¿qué pedidos (y clientes) recibieron el lote X?
-- La llave de detalle_pedido empieza por id_pedido, así que no sirve para buscar por lote.
CREATE INDEX ix_detalle_pedido_lote ON detalle_pedido (id_lote);

-- Pedidos de un cliente (historial y trazabilidad hasta el cliente).
CREATE INDEX ix_pedido_cliente ON pedido (id_cliente);

-- Trazabilidad hacia atrás: recepciones de un tanque en una fecha.
-- Compuesto: igualdad por tanque y rango por fecha y hora.
CREATE INDEX ix_recepcion_tanque_fecha ON recepcion (id_tanque, fecha_hora_recepcion);

-- Historial de entregas de una finca (y de su productor).
CREATE INDEX ix_recepcion_finca ON recepcion (id_finca);

-- Consulta inversa de la trazabilidad: ¿qué lotes usaron la leche del tanque T en la fecha F?
-- La llave de lote_origen empieza por id_lote, así que no sirve para buscar por tanque.
CREATE INDEX ix_lote_origen_tanque_fecha ON lote_origen (id_tanque, fecha_recepcion);

-- Lotes por vencer (control de inventario y regla RN-13).
CREATE INDEX ix_lote_vencimiento ON lote_produccion (fecha_vencimiento);

-- Lotes de un producto.
CREATE INDEX ix_lote_producto ON lote_produccion (id_producto);

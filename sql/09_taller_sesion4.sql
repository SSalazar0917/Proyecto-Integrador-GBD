-- =====================================================================
-- Proyecto integrador · Lácteos del Valle S.A.S.
-- Equipo: Sebastián Salazar y Luis Fernando Caicedo
-- 09_taller_sesion4.sql · Guía práctica de la sesión 4 (19-dic-2026)
-- Motor: PostgreSQL 16
-- =====================================================================
-- Resuelve el Momento 4 y las Actividades 1, 2 y 3 de la guía, aplicados
-- a NUESTRO modelo (sql/01 a 04). Los comandos de la guía son ejemplos.
--
-- Corre sobre una COPIA de la base, "lacteos_taller", porque las
-- actividades 1 y 2 cambian la estructura y el modelo oficial (18 tablas)
-- no se toca sin decisión del equipo:
--   Windows:  .\scripts\montar_bd.ps1 -Base lacteos_taller
--             psql -U postgres -d lacteos_taller -v ON_ERROR_STOP=1 -f sql/09_taller_sesion4.sql
--   Linux:    BASE=lacteos_taller bash scripts/montar_bd.sh
--             psql -d lacteos_taller -v ON_ERROR_STOP=1 -f sql/09_taller_sesion4.sql
-- Detalle y resultados: docs/taller-sesion4.md
-- =====================================================================

-- Protección: este script cambia la estructura; no debe correr en "lacteos".
DO $$
BEGIN
    IF current_database() <> 'lacteos_taller' THEN
        RAISE EXCEPTION 'Este script solo corre en la base lacteos_taller (estás en %)', current_database();
    END IF;
END $$;

SET search_path TO lacteos;

-- =====================================================================
-- MOMENTO 4 · Consultas de trazabilidad y analítica (sobre el modelo base)
-- =====================================================================

-- Consulta 1: trazabilidad completa lote → tanque/fecha → recepción → finca
-- → productor → calidad → cliente. En nuestro modelo un lote sale de varios
-- tanques y fechas (lote_origen), no de una sola recepción.
SELECT l.id_lote,
       pr.nombre                       AS producto,
       o.id_tanque,
       o.fecha_recepcion,
       o.id_recepcion,
       o.productor,
       o.finca,
       o.municipio                     AS origen,
       o.litros_recibidos              AS volumen_recepcion,
       CASE WHEN bool_and(pc.aprobada) THEN 'Aprobada' ELSE 'Rechazada' END AS calidad,
       c.nombre                        AS cliente_destino,
       p.id_pedido
FROM lote_produccion l
JOIN producto        pr ON pr.id_producto = l.id_producto
JOIN v_origen_lote   o  ON o.id_lote      = l.id_lote
JOIN prueba_calidad  pc ON pc.id_recepcion = o.id_recepcion
JOIN detalle_pedido  d  ON d.id_lote      = l.id_lote
JOIN pedido          p  ON p.id_pedido    = d.id_pedido
JOIN cliente         c  ON c.id_cliente   = p.id_cliente
GROUP BY l.id_lote, pr.nombre, o.id_tanque, o.fecha_recepcion, o.id_recepcion, o.productor,
         o.finca, o.municipio, o.litros_recibidos, c.nombre, p.id_pedido
ORDER BY l.id_lote, o.id_recepcion, p.id_pedido;

-- Consulta 2: balance de recepción por centro de acopio. La recepción llega
-- al centro a través del tanque. COALESCE y la condición del HAVING dejan
-- ver también los centros sin recepciones (la versión de la guía los omite).
SELECT ca.nombre                              AS centro,
       COUNT(r.id_recepcion)                  AS total_recepciones,
       COALESCE(SUM(r.litros), 0)             AS total_litros_recibidos,
       ROUND(AVG(r.temp_llegada), 2)          AS temp_promedio_c
FROM centro_acopio ca
LEFT JOIN tanque    t ON t.id_centro = ca.id_centro
LEFT JOIN recepcion r ON r.id_tanque = t.id_tanque
GROUP BY ca.id_centro, ca.nombre
HAVING COALESCE(SUM(r.litros), 0) > 1000.00 OR COUNT(r.id_recepcion) = 0
ORDER BY total_litros_recibidos DESC;

-- =====================================================================
-- ACTIVIDAD 1 · Varios productores por finca (relación N:M)
-- =====================================================================
-- Antes: finca.id_productor (cada finca de un solo productor, RN-01).
-- Después: productor_finca (id_productor, id_finca, porcentaje_participacion).
BEGIN;

CREATE TABLE productor_finca (
    id_productor              INTEGER      NOT NULL,
    id_finca                  INTEGER      NOT NULL,
    porcentaje_participacion  NUMERIC(5,2) NOT NULL,
    CONSTRAINT pk_productor_finca PRIMARY KEY (id_productor, id_finca),
    CONSTRAINT fk_productor_finca_productor FOREIGN KEY (id_productor)
        REFERENCES productor (id_productor) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_productor_finca_finca FOREIGN KEY (id_finca)
        REFERENCES finca (id_finca) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT ck_productor_finca_porcentaje CHECK (porcentaje_participacion BETWEEN 1 AND 100)
);
COMMENT ON TABLE productor_finca IS 'Participación de cada productor en cada finca (N:M). La suma por finca debe ser 100 %.';
COMMENT ON COLUMN productor_finca.porcentaje_participacion IS 'Porcentaje de la finca que corresponde al productor, entre 1 y 100.';

-- La llave empieza por id_productor; este índice sirve para buscar por finca.
CREATE INDEX ix_productor_finca_finca ON productor_finca (id_finca);

-- Migración: cada finca pasa con su productor actual al 100 %.
INSERT INTO productor_finca (id_productor, id_finca, porcentaje_participacion)
SELECT id_productor, id_finca, 100 FROM finca;

-- La vista de origen leía finca.id_productor; ahora pasa por productor_finca.
-- Devuelve una fila por productor de la finca y agrega su participación.
CREATE OR REPLACE VIEW v_origen_lote AS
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
       pd.nombre        AS productor,
       pf.porcentaje_participacion
FROM lote_origen o
JOIN recepcion r  ON r.id_tanque = o.id_tanque
                 AND r.fecha_hora_recepcion >= (o.fecha_recepcion::timestamp       AT TIME ZONE 'America/Bogota')
                 AND r.fecha_hora_recepcion <  ((o.fecha_recepcion + 1)::timestamp AT TIME ZONE 'America/Bogota')
JOIN finca           f  ON f.id_finca      = r.id_finca
JOIN productor_finca pf ON pf.id_finca     = f.id_finca
JOIN productor       pd ON pd.id_productor = pf.id_productor;

ALTER TABLE finca DROP CONSTRAINT fk_finca_productor;
ALTER TABLE finca DROP COLUMN id_productor;

-- La suma de participaciones por finca no cabe en un CHECK (cruza filas):
-- se controla con una vista, como las demás reglas entre filas.
CREATE VIEW v_control_participacion_finca AS
SELECT f.id_finca, f.nombre, COALESCE(SUM(pf.porcentaje_participacion), 0) AS total_porcentaje
FROM finca f
LEFT JOIN productor_finca pf ON pf.id_finca = f.id_finca
GROUP BY f.id_finca, f.nombre
HAVING COALESCE(SUM(pf.porcentaje_participacion), 0) <> 100;
COMMENT ON VIEW v_control_participacion_finca IS 'Fincas cuyos productores no suman 100 % (o sin productor).';

-- Datos de prueba: la finca 2 (El Recreo) pasa a ser 60 % del productor 1
-- y 40 % del productor 2.
UPDATE productor_finca SET porcentaje_participacion = 60 WHERE id_productor = 1 AND id_finca = 2;
INSERT INTO productor_finca (id_productor, id_finca, porcentaje_participacion) VALUES (2, 2, 40);

COMMIT;

-- Pruebas de la actividad 1
SELECT f.id_finca, f.nombre AS finca, p.nombre AS productor, pf.porcentaje_participacion
FROM productor_finca pf
JOIN finca f     ON f.id_finca     = pf.id_finca
JOIN productor p ON p.id_productor = pf.id_productor
ORDER BY f.id_finca, pf.porcentaje_participacion DESC;

SELECT count(*) AS fincas_que_no_suman_100 FROM v_control_participacion_finca;

-- El CHECK rechaza 0 % y 150 % (cada intento va en su propio bloque).
DO $$
BEGIN
    BEGIN
        INSERT INTO lacteos.productor_finca VALUES (3, 1, 0);
        RAISE NOTICE 'ERROR DE PRUEBA: se aceptó 0 %%';
    EXCEPTION WHEN check_violation THEN
        RAISE NOTICE 'Rechazado como se esperaba: 0 %% viola ck_productor_finca_porcentaje';
    END;
    BEGIN
        INSERT INTO lacteos.productor_finca VALUES (3, 1, 150);
        RAISE NOTICE 'ERROR DE PRUEBA: se aceptó 150 %%';
    EXCEPTION WHEN check_violation THEN
        RAISE NOTICE 'Rechazado como se esperaba: 150 %% viola ck_productor_finca_porcentaje';
    END;
END $$;

-- =====================================================================
-- ACTIVIDAD 2 · Vehículos y rutas de recolección
-- =====================================================================
-- Ya existía "ruta" (ruta fija de un centro). Se agregan:
--   vehiculo_tanque  : carrotanque de un centro de acopio.
--   ruta_recoleccion : un recorrido concreto: una ruta hecha por un vehículo en una fecha.
-- Cada recepción pasa a apuntar a su recorrido. recepcion.id_ruta se elimina:
-- con id_recoleccion → id_ruta sería una dependencia transitiva (rompe 3FN).
BEGIN;

CREATE TABLE vehiculo_tanque (
    id_vehiculo       INTEGER      GENERATED ALWAYS AS IDENTITY,
    placa             VARCHAR(6)   NOT NULL,
    capacidad_litros  NUMERIC(8,1) NOT NULL,
    id_centro         INTEGER      NOT NULL,
    CONSTRAINT pk_vehiculo_tanque PRIMARY KEY (id_vehiculo),
    CONSTRAINT uq_vehiculo_tanque_placa UNIQUE (placa),
    CONSTRAINT fk_vehiculo_tanque_centro FOREIGN KEY (id_centro)
        REFERENCES centro_acopio (id_centro) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT ck_vehiculo_tanque_placa CHECK (placa ~ '^[A-Z]{3}[0-9]{3}$'),
    CONSTRAINT ck_vehiculo_tanque_capacidad CHECK (capacidad_litros > 0)
);
COMMENT ON TABLE vehiculo_tanque IS 'Carrotanque que recoge leche en las fincas para un centro de acopio.';
COMMENT ON COLUMN vehiculo_tanque.placa IS 'Placa colombiana de vehículo: tres letras y tres números (ej. ABC123).';

CREATE TABLE ruta_recoleccion (
    id_recoleccion  INTEGER GENERATED ALWAYS AS IDENTITY,
    id_ruta         INTEGER NOT NULL,
    id_vehiculo     INTEGER NOT NULL,
    fecha           DATE    NOT NULL DEFAULT CURRENT_DATE,
    CONSTRAINT pk_ruta_recoleccion PRIMARY KEY (id_recoleccion),
    CONSTRAINT uq_ruta_recoleccion UNIQUE (id_ruta, id_vehiculo, fecha),
    CONSTRAINT fk_ruta_recoleccion_ruta FOREIGN KEY (id_ruta)
        REFERENCES ruta (id_ruta) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_ruta_recoleccion_vehiculo FOREIGN KEY (id_vehiculo)
        REFERENCES vehiculo_tanque (id_vehiculo) ON DELETE RESTRICT ON UPDATE RESTRICT
);
COMMENT ON TABLE ruta_recoleccion IS 'Recorrido de una ruta hecho por un vehículo en una fecha.';
CREATE INDEX ix_ruta_recoleccion_vehiculo_fecha ON ruta_recoleccion (id_vehiculo, fecha);

-- Regla: el vehículo y la ruta deben ser del mismo centro de acopio.
CREATE FUNCTION fn_recoleccion_mismo_centro() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF (SELECT id_centro FROM lacteos.ruta            WHERE id_ruta     = NEW.id_ruta)
       <>
       (SELECT id_centro FROM lacteos.vehiculo_tanque WHERE id_vehiculo = NEW.id_vehiculo) THEN
        RAISE EXCEPTION 'El vehículo % y la ruta % pertenecen a centros de acopio distintos',
            NEW.id_vehiculo, NEW.id_ruta;
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_recoleccion_mismo_centro
    BEFORE INSERT OR UPDATE OF id_ruta, id_vehiculo ON ruta_recoleccion
    FOR EACH ROW EXECUTE FUNCTION fn_recoleccion_mismo_centro();

-- Datos de prueba: tres carrotanques inventados (placas de prueba).
INSERT INTO vehiculo_tanque (placa, capacidad_litros, id_centro) VALUES
    ('PRB101', 3000, 1),   -- 1
    ('PRB102', 2500, 1),   -- 2
    ('PRB201', 2000, 2);   -- 3

-- Un recorrido por cada ruta y día que ya tenía recepciones.
-- Supuesto: cada ruta la cubre siempre el mismo vehículo.
INSERT INTO ruta_recoleccion (id_ruta, id_vehiculo, fecha)
SELECT DISTINCT r.id_ruta,
       CASE r.id_ruta WHEN 1 THEN 1 WHEN 2 THEN 2 ELSE 3 END,
       (r.fecha_hora_recepcion AT TIME ZONE 'America/Bogota')::date
FROM recepcion r
ORDER BY 3, 1;

-- La recepción pasa a apuntar a su recorrido.
ALTER TABLE recepcion ADD COLUMN id_recoleccion INTEGER;
UPDATE recepcion r
SET id_recoleccion = rr.id_recoleccion
FROM ruta_recoleccion rr
WHERE rr.id_ruta = r.id_ruta
  AND rr.fecha   = (r.fecha_hora_recepcion AT TIME ZONE 'America/Bogota')::date;
ALTER TABLE recepcion ALTER COLUMN id_recoleccion SET NOT NULL;
ALTER TABLE recepcion ADD CONSTRAINT fk_recepcion_recoleccion FOREIGN KEY (id_recoleccion)
    REFERENCES ruta_recoleccion (id_recoleccion) ON DELETE RESTRICT ON UPDATE RESTRICT;
CREATE INDEX ix_recepcion_recoleccion ON recepcion (id_recoleccion);
COMMENT ON COLUMN recepcion.id_recoleccion IS 'Recorrido (ruta, vehículo y fecha) en el que llegó la leche.';

-- El trigger ruta-tanque de 01_esquema.sql leía recepcion.id_ruta: se
-- reemplaza por uno que llega a la ruta a través del recorrido.
DROP TRIGGER trg_recepcion_mismo_centro ON recepcion;
DROP FUNCTION fn_recepcion_mismo_centro();
ALTER TABLE recepcion DROP CONSTRAINT fk_recepcion_ruta;
ALTER TABLE recepcion DROP COLUMN id_ruta;

CREATE FUNCTION fn_recepcion_mismo_centro() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF (SELECT ru.id_centro FROM lacteos.ruta_recoleccion rr
          JOIN lacteos.ruta ru ON ru.id_ruta = rr.id_ruta
         WHERE rr.id_recoleccion = NEW.id_recoleccion)
       <>
       (SELECT id_centro FROM lacteos.tanque WHERE id_tanque = NEW.id_tanque) THEN
        RAISE EXCEPTION 'El recorrido % y el tanque % pertenecen a centros de acopio distintos',
            NEW.id_recoleccion, NEW.id_tanque;
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_recepcion_mismo_centro
    BEFORE INSERT OR UPDATE OF id_recoleccion, id_tanque ON recepcion
    FOR EACH ROW EXECUTE FUNCTION fn_recepcion_mismo_centro();

-- Control: un recorrido no puede traer más leche que la capacidad del vehículo.
CREATE VIEW v_control_vehiculo_sobrecargado AS
SELECT rr.id_recoleccion, v.placa, rr.fecha, v.capacidad_litros, SUM(r.litros) AS litros_recogidos
FROM ruta_recoleccion rr
JOIN vehiculo_tanque v ON v.id_vehiculo    = rr.id_vehiculo
JOIN recepcion       r ON r.id_recoleccion = rr.id_recoleccion
GROUP BY rr.id_recoleccion, v.placa, rr.fecha, v.capacidad_litros
HAVING SUM(r.litros) > v.capacidad_litros;
COMMENT ON VIEW v_control_vehiculo_sobrecargado IS 'Recorridos que recogieron más litros que la capacidad del vehículo.';

COMMIT;

-- Pruebas de la actividad 2: litros por recorrido y vehículo
SELECT rr.id_recoleccion, rr.fecha, ru.nombre AS ruta, v.placa, v.capacidad_litros,
       COUNT(r.id_recepcion) AS recepciones, SUM(r.litros) AS litros_recogidos,
       ROUND(100 * SUM(r.litros) / v.capacidad_litros, 1) AS pct_ocupacion
FROM ruta_recoleccion rr
JOIN ruta            ru ON ru.id_ruta      = rr.id_ruta
JOIN vehiculo_tanque v  ON v.id_vehiculo   = rr.id_vehiculo
JOIN recepcion       r  ON r.id_recoleccion = rr.id_recoleccion
GROUP BY rr.id_recoleccion, rr.fecha, ru.nombre, v.placa, v.capacidad_litros
ORDER BY rr.fecha, rr.id_recoleccion;

SELECT count(*) AS recorridos_sobrecargados FROM v_control_vehiculo_sobrecargado;

-- Las reglas nuevas rechazan datos inválidos.
DO $$
BEGIN
    BEGIN
        INSERT INTO lacteos.vehiculo_tanque (placa, capacidad_litros, id_centro) VALUES ('AB1234', 1000, 1);
        RAISE NOTICE 'ERROR DE PRUEBA: se aceptó la placa AB1234';
    EXCEPTION WHEN check_violation THEN
        RAISE NOTICE 'Rechazado como se esperaba: placa AB1234 viola ck_vehiculo_tanque_placa';
    END;
    BEGIN
        INSERT INTO lacteos.ruta_recoleccion (id_ruta, id_vehiculo, fecha) VALUES (3, 1, '2026-12-12');
        RAISE NOTICE 'ERROR DE PRUEBA: se aceptó un vehículo de otro centro';
    EXCEPTION WHEN raise_exception THEN
        RAISE NOTICE 'Rechazado como se esperaba: %', SQLERRM;
    END;
END $$;

-- =====================================================================
-- ACTIVIDAD 3 · Recepciones con calidad fuera de rango
-- =====================================================================
-- Criterios de la guía: temperatura de carga > 6,0 °C, o acidez fuera de
-- 0,13–0,17 %. La acidez es una prueba fisicoquímica (en la guía dice
-- "microbiológica"); su rango sale de tipo_prueba (Decreto 616 de 2006),
-- que coincide con el de la guía. Nota: nuestro umbral de alerta de
-- temperatura es 4 °C (calidad.md); aquí se usa 6,0 °C porque lo pide la guía.

-- Dato de prueba para que el criterio de acidez tenga un caso:
-- la recepción 2 no tenía prueba de acidez; se registra con 0,19 %.
INSERT INTO prueba_calidad (id_recepcion, id_tipo_prueba, valor, aprobada)
SELECT 2, id_tipo_prueba, 0.19, FALSE FROM tipo_prueba WHERE nombre = 'Acidez';

SELECT r.id_recepcion,
       (r.fecha_hora_recepcion AT TIME ZONE 'America/Bogota')::timestamp(0) AS fecha_hora,
       f.nombre                AS finca,
       r.id_tanque,
       r.litros,
       r.temp_llegada          AS temperatura_c,
       a.valor                 AS acidez_pct,
       CONCAT_WS(' y ',
           CASE WHEN r.temp_llegada > 6.0 THEN 'temperatura > 6,0 °C' END,
           CASE WHEN a.valor < t.limite_minimo OR a.valor > t.limite_maximo
                THEN 'acidez fuera de ' || trim_scale(t.limite_minimo) || '–' || trim_scale(t.limite_maximo) || ' %' END
       )                       AS motivo
FROM recepcion r
JOIN finca f ON f.id_finca = r.id_finca
CROSS JOIN (SELECT id_tipo_prueba, limite_minimo, limite_maximo
            FROM tipo_prueba WHERE nombre = 'Acidez') t
LEFT JOIN prueba_calidad a ON a.id_recepcion = r.id_recepcion
                          AND a.id_tipo_prueba = t.id_tipo_prueba
WHERE r.temp_llegada > 6.0
   OR a.valor < t.limite_minimo
   OR a.valor > t.limite_maximo
ORDER BY r.fecha_hora_recepcion;

-- Complemento: recepciones a las que no se les midió la acidez (completitud).
SELECT r.id_recepcion, f.nombre AS finca, r.temp_llegada
FROM recepcion r
JOIN finca f ON f.id_finca = r.id_finca
WHERE NOT EXISTS (SELECT 1 FROM prueba_calidad p
                  JOIN tipo_prueba t ON t.id_tipo_prueba = p.id_tipo_prueba
                  WHERE p.id_recepcion = r.id_recepcion AND t.nombre = 'Acidez')
ORDER BY r.id_recepcion;

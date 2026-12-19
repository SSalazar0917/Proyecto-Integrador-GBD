# Taller sesión 4 · Guía práctica PostgreSQL aplicada a nuestro modelo

**Proyecto integrador:** Plataforma de gestión y trazabilidad para la cadena láctea · Lácteos del Valle S.A.S.\
**Asignatura:** Modelado y Construcción de Bases de Datos Relacionales\
**Diplomado:** Gestión de Bases de Datos\
**Elaborado por:** Sebastián Salazar y Luis Fernando Caicedo\
**Fecha:** 19 de diciembre de 2026\
**Script:** [sql/09_taller_sesion4.sql](../sql/09_taller_sesion4.sql)\
**Guía con capturas de pgAdmin:** [entregas/Guia_Sesion4_con_capturas.docx](../entregas/Guia_Sesion4_con_capturas.docx) (capturas en [img/taller-sesion4/](img/taller-sesion4/))

## 1. Qué pide la guía y cómo se resolvió

La guía «Guía práctica de laboratorio SQL: implementación en PostgreSQL» (sesión 4) tiene cuatro momentos y tres actividades. Sus comandos son ejemplos: aquí se aplican al modelo que el equipo ya implementó, normalizado hasta FNBC con 18 tablas ([mer.md](mer.md), [diseno-fisico.md](diseno-fisico.md)).

| Parte de la guía | Dónde queda resuelta |
| --- | --- |
| Momento 1 · Base de datos y esquema | [01_esquema.sql](../sql/01_esquema.sql): base `lacteos`, esquema `lacteos` con comentario |
| Momento 2 · DDL del esquema normalizado | [01_esquema.sql](../sql/01_esquema.sql): 18 tablas, 18 PK, 10 UNIQUE, 18 FK con `RESTRICT`, 14 `CHECK` y un *trigger* |
| Momento 3 · Datos de prueba (DML) | [04_datos_prueba.sql](../sql/04_datos_prueba.sql): datos coherentes que cumplen todas las restricciones |
| Momento 4 · Consultas de trazabilidad | Sección 3 de este documento y [07_consultas.sql](../sql/07_consultas.sql) |
| Actividad 1 · Varios productores por finca | Sección 4 |
| Actividad 2 · Vehículos y rutas de recolección | Sección 5 |
| Actividad 3 · Calidad fuera de rango | Sección 6 |

**Las actividades 1 y 2 cambian la estructura.** Por eso el script corre sobre una copia, `lacteos_taller`, y el modelo oficial no cambia hasta que el equipo decida adoptarlas. El script se niega a correr en otra base.

```powershell
.\scripts\montar_bd.ps1 -Base lacteos_taller
psql -U postgres -d lacteos_taller -v ON_ERROR_STOP=1 -f sql/09_taller_sesion4.sql
```

Todos los resultados de este documento salen de ejecutar ese script en PostgreSQL 16.

## 2. Diferencias entre el ejemplo de la guía y nuestro modelo

Se anotan porque la rúbrica evalúa sintaxis, integridad y consultas, y nuestro modelo resuelve algunos puntos de otra forma.

| Tema | Ejemplo de la guía | Nuestro modelo | Por qué |
| --- | --- | --- | --- |
| Origen del lote | `lote_produccion.id_recepcion`: un lote sale de **una** recepción | `lote_origen (id_lote, id_tanque, fecha_recepcion)`: un lote mezcla leche de varios tanques y días | La llave del caso es (Lote, Tanque, Fecha) (RN-12) |
| Pruebas de calidad | Una fila por recepción, con columnas de grasa y acidez (relación 1:1) | `tipo_prueba` + `prueba_calidad`: una fila por prueba, con su límite legal | Evita un grupo repetido: agregar una prueba no obliga a cambiar la tabla (FNBC) |
| Recepción y centro | `recepcion.id_centro_acopio` | La recepción va a un tanque, y el tanque pertenece a un centro | El centro se deduce del tanque; guardarlo dos veces permitiría contradicciones |
| Llaves autoincrementales | `SERIAL` | `INTEGER GENERATED ALWAYS AS IDENTITY` | Es la forma estándar SQL desde PostgreSQL 10; hace lo mismo que `SERIAL` y además impide escribir el id a mano |
| Acción referencial | `ON UPDATE CASCADE` en una FK | `ON DELETE RESTRICT ON UPDATE RESTRICT` en las 18 | Los identificadores no cambian y el historial no se puede borrar en cascada ([diseno-fisico.md](diseno-fisico.md#4-restricciones-y-acciones-referenciales)) |
| Temperatura | `CHECK` de 0 a 12 °C; la tabla de tipos habla de ≤ 6,0 °C | `CHECK` de -5 a 40 °C (error de captura) y alerta por encima de 4 °C | El Decreto 616 de 2006 pide enfriar a 4 °C ([calidad.md](calidad.md)) |

**Errores en los comandos de ejemplo** (útiles si alguien los ejecuta tal cual):

- `\c bd_lacteos_valle;` es un comando de psql: no funciona en la Query Tool de pgAdmin.
- El `INSERT INTO centro_acopio` usa la columna `nombre_nombre`, que no existe (la tabla define `nombre_centro`). Ese insert falla y arrastra los que dependen de él.
- La consulta 2 aplica `HAVING SUM(...) > 1000` sobre un `LEFT JOIN`: los centros sin recepciones tienen suma nula y desaparecen del resultado.
- La actividad 3 llama "microbiológica" a la acidez, que es una prueba fisicoquímica.

## 3. Momento 4 · Consultas de trazabilidad

### Consulta 1 · Trazabilidad completa

Lote → tanque y fecha → recepción → finca → productor → calidad → cliente. Usa la vista `v_origen_lote` y los pedidos del lote.

| Lote | Producto | Tanque | Fecha | Recepción | Productor | Finca | Litros | Calidad | Cliente | Pedido |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | Leche entera | 1 | 10-12-2026 | 1 | Productor de prueba Uno | La Esperanza | 820,0 | Aprobada | Supermercado de prueba A | 1 |
| 1 | Leche entera | 1 | 10-12-2026 | 1 | Productor de prueba Uno | La Esperanza | 820,0 | Aprobada | Supermercado de prueba B | 2 |
| 1 | Leche entera | 1 | 10-12-2026 | 2 | Productor de prueba Uno | El Recreo | 690,0 | Aprobada | Supermercado de prueba A | 1 |
| 1 | Leche entera | 1 | 10-12-2026 | 2 | Productor de prueba Uno | El Recreo | 690,0 | Aprobada | Supermercado de prueba B | 2 |
| 1 | Leche entera | 2 | 10-12-2026 | 3 | Productor de prueba Dos | Villa Clara | 900,0 | Aprobada | Supermercado de prueba A | 1 |
| 1 | Leche entera | 2 | 10-12-2026 | 3 | Productor de prueba Dos | Villa Clara | 900,0 | Aprobada | Supermercado de prueba B | 2 |
| 2 | Yogur natural | 1 | 11-12-2026 | 4 | Productor de prueba Uno | La Esperanza | 760,0 | Aprobada | Supermercado de prueba A | 1 |
| 2 | Yogur natural | 1 | 11-12-2026 | 4 | Productor de prueba Uno | La Esperanza | 760,0 | Aprobada | Comedor institucional de prueba | 3 |

**Lectura:** cada fila combina un origen con un cliente, así que los litros se repiten: no se deben sumar en este resultado. El lote 3 no aparece porque no se ha despachado (el `JOIN` con pedidos lo excluye). Para consultas separadas de origen y destino están C1 y C2 de [07_consultas.sql](../sql/07_consultas.sql).

### Consulta 2 · Balance de recepción por centro de acopio

La recepción llega al centro a través del tanque. Se agrupa por centro y se filtran los que superan 1.000 litros.

| Centro | Recepciones | Litros recibidos | Temperatura promedio |
| --- | --- | --- | --- |
| Centro de acopio Buga | 5 | 3.710,0 | 4,52 °C |

El centro de Tuluá recibió 980 litros, por debajo del umbral, y por eso no aparece. La versión del equipo agrega `OR COUNT(r.id_recepcion) = 0` para que un centro sin recepciones sí aparezca (con 0 litros) en vez de perderse.

## 4. Actividad 1 · Varios productores por finca (N:M)

**Antes:** `finca.id_productor`: cada finca de un solo productor (regla RN-01, aún por validar con las áreas).\
**Después:** tabla intermedia `productor_finca`.

```sql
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
```

**Pasos del cambio**, todos en una transacción:

1. Crear `productor_finca` y un índice por `id_finca`, porque la llave empieza por `id_productor` y no sirve para buscar por finca.
2. Migrar los datos: cada finca pasa con su productor actual al 100 %.
3. Rehacer la vista `v_origen_lote`, que leía `finca.id_productor`. Ahora pasa por `productor_finca` y muestra el porcentaje.
4. Borrar la FK y la columna `finca.id_productor`.
5. Crear el control `v_control_participacion_finca`. La suma por finca debe ser 100 %, y esa regla cruza filas, así que no cabe en un `CHECK`.

**Prueba:** la finca El Recreo queda compartida.

| Finca | Productor | Participación |
| --- | --- | --- |
| La Esperanza | Productor de prueba Uno | 100 % |
| El Recreo | Productor de prueba Uno | 60 % |
| El Recreo | Productor de prueba Dos | 40 % |
| Villa Clara | Productor de prueba Dos | 100 % |
| Monteverde | Lechería de prueba S.A.S. | 100 % |

- `v_control_participacion_finca` devuelve 0 fincas: todas suman 100 %.
- El `CHECK` rechazó 0 % y 150 % (`ck_productor_finca_porcentaje`).

**Efecto en la trazabilidad:** la vista de origen ahora devuelve una fila por productor de la finca. Una recepción de El Recreo aparece dos veces (60 % y 40 %), así que sus litros no se deben sumar sin agrupar por recepción.

## 5. Actividad 2 · Vehículos y rutas de recolección

Nuestro modelo ya tenía `ruta` (la ruta fija de un centro). Se agregan dos tablas:

- **`vehiculo_tanque`**: el carrotanque, con placa única (`CHECK` de formato colombiano `AAA000`), capacidad en litros y centro de acopio.
- **`ruta_recoleccion`**: el recorrido concreto, es decir, una ruta hecha por un vehículo en una fecha. Su llave candidata es `(id_ruta, id_vehiculo, fecha)`.

Cada recepción pasa a apuntar a su recorrido con `recepcion.id_recoleccion`. **`recepcion.id_ruta` se elimina:** como `id_recoleccion → id_ruta`, guardar las dos sería una dependencia transitiva, y eso rompe la 3FN.

```sql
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
```

**Reglas:**

| Regla | Cómo se implementa |
| --- | --- |
| Vehículo y ruta del mismo centro | *Trigger* `trg_recoleccion_mismo_centro` |
| Recorrido y tanque de la recepción del mismo centro | *Trigger* `trg_recepcion_mismo_centro`, rehecho: antes leía `recepcion.id_ruta`, ahora llega a la ruta por el recorrido |
| Un recorrido no trae más leche que la capacidad del vehículo | Vista de control `v_control_vehiculo_sobrecargado` (cruza filas) |

**Prueba:** las recepciones existentes se asignaron a 5 recorridos con tres carrotanques de prueba (placas inventadas PRB101, PRB102 y PRB201). *Supuesto:* cada ruta la cubre siempre el mismo vehículo.

| Recorrido | Fecha | Ruta | Placa | Capacidad | Recepciones | Litros | Ocupación |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 10-12-2026 | Ruta Norte | PRB101 | 3.000 | 2 | 1.720 | 57,3 % |
| 2 | 10-12-2026 | Ruta Sur | PRB102 | 2.500 | 1 | 690 | 27,6 % |
| 3 | 11-12-2026 | Ruta Norte | PRB101 | 3.000 | 1 | 760 | 25,3 % |
| 4 | 11-12-2026 | Ruta Sur | PRB102 | 2.500 | 1 | 540 | 21,6 % |
| 5 | 11-12-2026 | Ruta Centro | PRB201 | 2.000 | 1 | 980 | 49,0 % |

- Ningún recorrido está sobrecargado.
- Se rechazó la placa `AB1234` (`ck_vehiculo_tanque_placa`).
- Se rechazó asignar el vehículo 1 (Buga) a la ruta 3 (Tuluá): *"El vehículo 1 y la ruta 3 pertenecen a centros de acopio distintos"*.

## 6. Actividad 3 · Recepciones con calidad fuera de rango

Criterios de la guía: temperatura de carga mayor que 6,0 °C, o acidez fuera de 0,13–0,17 %.

- La temperatura es `recepcion.temp_llegada`.
- La acidez es una fila de `prueba_calidad`. Su rango se lee de `tipo_prueba`, donde está registrado según el Decreto 616 de 2006 (0,13–0,17 %, el mismo de la guía). Así la consulta no repite números fijos: si cambia la norma, cambia la tabla.
- Nuestro umbral de alerta de temperatura es 4 °C ([calidad.md](calidad.md)). Aquí se usa 6,0 °C porque lo pide la guía.

```sql
SELECT r.id_recepcion,
       (r.fecha_hora_recepcion AT TIME ZONE 'America/Bogota')::timestamp(0) AS fecha_hora,
       f.nombre AS finca, r.id_tanque, r.litros,
       r.temp_llegada AS temperatura_c,
       a.valor        AS acidez_pct,
       CONCAT_WS(' y ',
           CASE WHEN r.temp_llegada > 6.0 THEN 'temperatura > 6,0 °C' END,
           CASE WHEN a.valor < t.limite_minimo OR a.valor > t.limite_maximo
                THEN 'acidez fuera de ' || trim_scale(t.limite_minimo) || '–'
                     || trim_scale(t.limite_maximo) || ' %' END) AS motivo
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
```

Para que el criterio de acidez tuviera un caso, se registró en la copia una prueba de acidez de 0,19 % para la recepción 2, que no tenía esa prueba.

| Recepción | Fecha y hora | Finca | Tanque | Litros | Temperatura | Acidez | Motivo |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 2 | 10-12-2026 06:40 | El Recreo | 1 | 690 | 4,0 °C | 0,19 % | acidez fuera de 0,13–0,17 % |
| 6 | 11-12-2026 07:00 | Villa Clara | 2 | 540 | 6,8 °C | — | temperatura > 6,0 °C |

**Hallazgo de completitud:** a 4 de las 6 recepciones (3, 4, 5 y 6) no se les midió la acidez. El criterio de acidez no las puede evaluar, y por eso el script incluye una consulta complementaria que las lista. La recepción 6, además, ya estaba rechazada por mesófilos.

## 7. Conclusiones y pendientes

- Los momentos 1 a 3 ya estaban cubiertos por la implementación de la sesión 3. El momento 4 y las tres actividades quedaron resueltos y probados en `lacteos_taller`.
- **Pendiente de decisión del equipo:** adoptar o no las actividades 1 y 2 en el modelo oficial. Adoptarlas pasaría de 18 a 21 tablas y cambiaría RN-01 (finca de un solo productor), el MER, la normalización, el diccionario y el prototipo. Antes conviene validar RN-01 con las áreas (SCRUM-14).
- Las diferencias de la sección 2 sirven para la conversación pendiente con la docente sobre las tablas (SCRUM-24).

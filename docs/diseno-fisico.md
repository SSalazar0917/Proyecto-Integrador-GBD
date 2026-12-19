# Diseño físico e implementación

**Proyecto:** Lácteos del Valle S.A.S. · Modelado y Construcción de BD relacionales
**Equipo:** Sebastián Salazar y Luis Fernando Caicedo
**Sesión:** 12-dic-2026 (diseño físico e implementación)
**Motor:** PostgreSQL 16 · **Esquema:** `lacteos`
**Resultado:** el esquema normalizado de [mer.md](mer.md) quedó implementado en scripts SQL probados: 18 tablas, 7 índices adicionales, 8 vistas y 1 regla de negocio con *trigger*.

| Script | Contenido |
| --- | --- |
| [sql/01_esquema.sql](../sql/01_esquema.sql) | Esquema, tablas, tipos, restricciones, comentarios y *trigger* |
| [sql/02_indices.sql](../sql/02_indices.sql) | Índices según los patrones de acceso |
| [sql/03_vistas.sql](../sql/03_vistas.sql) | Vistas de trazabilidad y de control de calidad |
| [sql/04_datos_prueba.sql](../sql/04_datos_prueba.sql) | Datos de prueba pequeños e inventados |
| [sql/05_prueba_rendimiento.sql](../sql/05_prueba_rendimiento.sql) | Volumen sintético y planes de ejecución |
| [sql/06_diccionario_datos.sql](../sql/06_diccionario_datos.sql) | Consulta que genera el [diccionario de datos](diccionario-datos.md) |
| [sql/07_consultas.sql](../sql/07_consultas.sql) | Consultas de trazabilidad e indicadores (RF-10 a RF-13), sesión del 19-dic |

---

## 1. Del esquema lógico al motor

Se eligió **PostgreSQL** porque es el motor de referencia del curso y tiene servicio administrado en las dos nubes del proyecto (Azure Database for PostgreSQL y Amazon RDS). Todos los objetos viven en un esquema propio, `lacteos`, para separarlos de otros sistemas.

La correspondencia con el diseño lógico se verificó contra el catálogo de la base:

| Diseño lógico ([mer.md](mer.md)) | Implementación | ¿Coincide? |
| --- | --- | --- |
| 18 tablas | 18 tablas | ✔ |
| Llaves primarias, incluidas 3 compuestas | 18 `PRIMARY KEY` | ✔ |
| Llaves candidatas | 10 `UNIQUE` | ✔ |
| Relaciones 1:N y N:M | 18 `FOREIGN KEY` | ✔ |
| Reglas de dominio ([calidad.md](calidad.md)) | 14 `CHECK` y columnas `NOT NULL` | ✔ |
| Regla ruta-tanque del mismo centro | *Trigger* `trg_recepcion_mismo_centro` | ✔ |

## 2. Convenciones de nombres

Un mismo patrón para todos los objetos hace que el diseño se lea sin tener que adivinar:

| Objeto | Patrón | Ejemplo |
| --- | --- | --- |
| Tabla | singular, minúsculas, `snake_case` | `lote_produccion` |
| Llave primaria (columna) | `id_<tabla>` | `id_lote` |
| Llave foránea (columna) | mismo nombre que la llave a la que apunta | `recepcion.id_tanque` |
| Restricción de llave primaria | `pk_<tabla>` | `pk_recepcion` |
| Llave foránea | `fk_<tabla>_<referencia>` | `fk_recepcion_tanque` |
| Valor único | `uq_<tabla>_<columnas>` | `uq_cliente_nit` |
| Validación | `ck_<tabla>_<regla>` | `ck_lote_vencimiento` |
| Índice | `ix_<tabla>_<columnas>` | `ix_recepcion_tanque_fecha` |
| Vista | `v_<propósito>` | `v_trazabilidad_lote_cliente` |
| Función y *trigger* | `fn_` y `trg_` | `trg_recepcion_mismo_centro` |

Así, cuando el motor rechaza un dato, el nombre de la restricción dice qué regla se violó.

## 3. Tipos de datos

El tipo se ajustó al dominio de cada dato: lo bastante amplio para los valores válidos, pero no tanto que admita valores absurdos o gaste espacio.

| Dato | Tipo | Por qué |
| --- | --- | --- |
| Identificadores | `INTEGER GENERATED ALWAYS AS IDENTITY` | La base genera el número con una secuencia y no deja escribirlo a mano. `INTEGER` alcanza para más de 2.000 millones de filas. |
| Litros y capacidades | `NUMERIC(8,1)` | Exacto, con un decimal; hasta 9.999.999,9 litros. `FLOAT` daría errores de redondeo. |
| Temperatura | `NUMERIC(4,1)` | Un decimal, entre -999,9 y 999,9; el `CHECK` lo limita a -5 y 40 °C. |
| Resultados de laboratorio y límites | `NUMERIC(14,3)` | Cubre desde la densidad (1,031 g/ml) hasta recuentos de bacterias (700.000 UFC/ml), con tres decimales. |
| Precios | `NUMERIC(12,2)` | Dinero en pesos, sin errores de redondeo. |
| Cantidades de unidades | `INTEGER` | Las unidades no tienen decimales. |
| Fecha y hora de recepción | `TIMESTAMPTZ` | Guarda la zona horaria; evita errores al cruzar con las lecturas de los sensores, que pueden venir en otra zona horaria. |
| Fechas de lote y pedido | `DATE` | Solo importa el día. |
| Textos | `VARCHAR(n)` | El límite es parte del dominio: un NIT no tiene 200 caracteres. |
| Listas cerradas (categoría, estado, tipo de cliente) | `VARCHAR` + `CHECK ... IN (...)` | Más fácil de ampliar que un tipo `ENUM`. |
| Aprobada | `BOOLEAN NOT NULL` | Solo dos valores; nunca desconocido. |

## 4. Restricciones y acciones referenciales

- **Claves:** `PRIMARY KEY` en todas las tablas; `UNIQUE` en las llaves candidatas; `FOREIGN KEY` en todas las relaciones.
- **Validación:** `NOT NULL` en todo dato obligatorio y 14 reglas `CHECK`. Solo son opcionales `productor.telefono` y los límites y la norma de `tipo_prueba`, que quedan vacíos cuando la norma no fija un límite.
- **Valores por defecto:** la fecha y hora de recepción, la fecha de producción y la de pedido toman la fecha actual; `pedido.estado` empieza en `'registrado'` y `inventario.cantidad_disponible` en 0.
- **Acción referencial: `ON DELETE RESTRICT` y `ON UPDATE RESTRICT` en las 18 llaves foráneas.** La trazabilidad necesita el historial completo: borrar un lote en cascada haría desaparecer su origen y sus despachos. Los identificadores nunca cambian, así que tampoco hace falta propagar actualizaciones. `SET NULL` no aplica porque ninguna llave foránea admite nulos.

Se probaron con datos inválidos y el motor los rechazó todos: litros negativos, ruta y tanque de centros distintos, borrar un lote despachado, NIT duplicado, vencimiento anterior a la producción, estado fuera de la lista y escribir un id a mano.

## 5. Índices

PostgreSQL crea un índice por cada `PRIMARY KEY` y `UNIQUE`, pero **no indexa las llaves foráneas**. Se agregaron solo los índices que apoyan consultas frecuentes o críticas. Todos son **B-tree**, porque sirven tanto para igualdad como para rangos y ordenamiento. Un índice *hash* solo sirve para igualdad, y aquí casi todas las búsquedas incluyen rangos de fechas.

| Índice | Consulta que apoya |
| --- | --- |
| `ix_detalle_pedido_lote` | Trazabilidad hacia adelante: qué pedidos llevaron el lote X. La llave de `detalle_pedido` empieza por `id_pedido` y no sirve para buscar por lote. |
| `ix_pedido_cliente` | Pedidos de un cliente. |
| `ix_recepcion_tanque_fecha` | Trazabilidad hacia atrás: recepciones de un tanque en un día. Compuesto: igualdad por tanque y rango por fecha. |
| `ix_recepcion_finca` | Historial de entregas de una finca o de un productor. |
| `ix_lote_origen_tanque_fecha` | Qué lotes usaron la leche de un tanque en una fecha (por ejemplo, si una recepción sale mala después). |
| `ix_lote_vencimiento` | Lotes próximos a vencer (RN-13). |
| `ix_lote_producto` | Lotes de un producto. |

**No se crearon índices** en `prueba_calidad.id_recepcion`, `inventario.id_lote` ni `lote_origen.id_lote`, porque ya los cubren sus llaves únicas o primarias, que empiezan por esa columna. Tampoco en las tablas de catálogo, porque son pequeñas. Cada índice ocupa espacio y hace más lenta cada escritura: `ix_recepcion_tanque_fecha` ocupa 9,3 MB frente a 14 MB de la tabla.

## 6. Plan de ejecución

Con [05_prueba_rendimiento.sql](../sql/05_prueba_rendimiento.sql) se generaron unos dos años de operación inventada: 219.006 recepciones, 14.603 lotes, 36.503 pedidos y 109.504 líneas de pedido. Luego se comparó con `EXPLAIN ANALYZE` la misma consulta con y sin los índices:

| Consulta (lote 5000) | Con índice | Sin índice | Diferencia |
| --- | --- | --- | --- |
| Hacia adelante: lote → clientes (8 filas) | 0,07 ms · *Index Scan* sobre `ix_detalle_pedido_lote` | 1,16 ms · recorre toda la llave primaria de `detalle_pedido` | ≈ 16 veces |
| Hacia atrás: lote → recepciones → productores (10 filas) | 0,32 ms · *Bitmap Index Scan* sobre `ix_recepcion_tanque_fecha` | 20,1 ms · *Parallel Seq Scan* que lee las 219.006 recepciones | ≈ 60 veces |

**Lectura:** sin el índice, la consulta hacia atrás lee la tabla completa para quedarse con 10 filas. Con el índice, va directo a las recepciones de ese tanque y ese día. La diferencia crece con el volumen: cada año de operación suma unas 110.000 recepciones.

Los tiempos son de un entorno de prueba; en la nube serán distintos, pero la proporción se mantiene porque depende de cuántas filas se leen.

## 7. Vistas

Las vistas guardan la consulta, no los datos: cada vez que se consultan, leen las tablas. Por eso no rompen la normalización.

| Vista | Para qué |
| --- | --- |
| `v_trazabilidad_lote_cliente` | Lote → pedido → cliente. Responde la primera mitad de la pregunta guía. |
| `v_origen_lote` | Lote → tanque y fecha → recepciones → finca → productor. Interpreta el día en hora de Colombia. |
| `v_control_recepcion_sin_prueba` | Completitud: recepciones sin pruebas. |
| `v_control_lote_sin_origen` | Completitud: lotes sin origen. |
| `v_control_consumo_tanque` | Consistencia: lotes que usaron más leche de la recibida. |
| `v_control_lote_despachado_sin_aprobacion` | RN-09: lotes despachados con leche no aprobada. |
| `v_control_prueba_fuera_de_limite` | Exactitud: pruebas aprobadas con valores fuera de los límites del Decreto 616 de 2006. |
| `v_control_recepcion_caliente` | Alerta: leche recibida a más de 4 °C. |

Las de control implementan las consultas de [calidad.md](calidad.md): si devuelven filas, hay un problema. Con los datos de prueba todas devuelven cero, y al despachar a propósito un lote con leche rechazada, `v_control_lote_despachado_sin_aprobacion` lo detectó.

## 8. Organización física

- **Páginas o bloques:** PostgreSQL guarda cada tabla en páginas de 8 kB. Con el volumen de prueba, `recepcion` ocupa 14 MB (unas 1.800 páginas). Es la tabla que más crece.
- **Particionamiento:** por ahora **no se particiona**, porque un par de años caben sin problema y los índices resuelven las consultas. Si `recepcion` llega a varios millones de filas, se propone particionarla por rango de año sobre `fecha_hora_recepcion`. Así, las consultas de un periodo leen solo su partición, y los años viejos se pueden archivar en el Data Lake. Particionar no duplica datos: los reparte en conjuntos.

## 9. Desnormalización

**Decisión: no se desnormaliza.** Las consultas críticas (trazabilidad hacia adelante y hacia atrás) responden en menos de 1 ms con los índices, así que duplicar datos no daría un beneficio que compense el riesgo de inconsistencias.

Se evaluó y se descartó guardar el nombre del cliente o del producto dentro de `detalle_pedido`. Ahorraría *joins*, pero habría que actualizarlo en cada cambio de nombre. Las vistas dan la misma comodidad sin duplicar.

Si en el futuro los indicadores de gerencia (litros por día, ventas por mes) se vuelven lentos, la opción controlada es una **vista materializada** que se refresque cada noche. Esa redundancia queda aislada y se regenera desde las tablas normalizadas.

## 10. Cómo ejecutar

La forma rápida es el script de montaje, que crea la base `lacteos` y corre los scripts 01 a 04 en orden:

- **Windows (PowerShell):** `powershell -ExecutionPolicy Bypass -File .\scripts\montar_bd.ps1` (pide la contraseña del usuario `postgres`; `-ExecutionPolicy Bypass` evita que Windows bloquee el script). Probado el 19-dic-2026.
- **Linux o macOS:** `bash scripts/montar_bd.sh`

Al final muestra 18 tablas y 8 vistas. Para hacerlo a mano:

```bash
createdb lacteos
psql -d lacteos -f sql/01_esquema.sql
psql -d lacteos -f sql/02_indices.sql
psql -d lacteos -f sql/03_vistas.sql
psql -d lacteos -f sql/04_datos_prueba.sql   # opcional: datos de ejemplo
```

`05_prueba_rendimiento.sql` llena la base con volumen sintético: córrelo solo en una base de pruebas.

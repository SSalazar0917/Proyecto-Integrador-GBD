# Normalización del modelo relacional

**Proyecto:** Lácteos del Valle S.A.S. · Modelado y Construcción de BD relacionales
**Equipo:** Sebastián Salazar y Luis Fernando Caicedo
**Fecha:** 5-dic-2026
**Resultado:** las 18 tablas del [esquema relacional](mer.md#5-esquema-relacional-normalizado) cumplen 1FN, 2FN, 3FN y FNBC.

---

## 1. Punto de partida: la planilla de recepción

Para mostrar el proceso se parte de una planilla de recepción como la que llevaría hoy un centro de acopio con sus archivos sueltos. Es un ejemplo ilustrativo: el caso no trae la planilla real.

| id_recepcion | fecha_hora | documento_productor | nombre_productor | finca | municipio | tanque | centro | litros | pruebas |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 101 | 2026-12-05 06:10 | 1.111.111 | Ana Ruiz | La Esperanza | Buga | T03 | CA-01 | 420 | grasa 3,4 %; UFC 50.000 UFC/ml |
| 102 | 2026-12-05 06:25 | 1.111.111 | Ana Ruiz | El Recreo | Tuluá | T03 | CA-01 | 310 | grasa 3,6 % |

Problemas de esta planilla:

- **Pruebas en una sola celda:** no se puede buscar ni comparar un parámetro.
- **Datos repetidos:** el nombre del productor y los datos de la finca se copian en cada recepción.
- **Anomalías:** si el productor cambia de nombre hay que corregirlo en todas sus filas (actualización); no se puede registrar una finca que aún no ha entregado leche (inserción); si se borra la única recepción de una finca, se pierden los datos de la finca (eliminación).

## 2. Primera forma normal (1FN)

**Regla:** todos los valores son atómicos y no hay grupos repetidos.

La columna `pruebas` guarda varios valores. Se separa en una tabla con una fila por prueba:

- `recepcion`(**id_recepcion**, fecha_hora, documento_productor, nombre_productor, finca, municipio, tanque, centro, litros)
- `prueba_calidad`(**id_recepcion, tipo_prueba**, valor, unidad)

## 3. Segunda forma normal (2FN)

**Regla:** está en 1FN y ningún atributo depende solo de una parte de una llave compuesta.

En `prueba_calidad` la llave es (id_recepcion, tipo_prueba), pero `unidad` depende solo de `tipo_prueba` (la grasa siempre se mide en %). Es una dependencia parcial, así que el tipo de prueba pasa a su propia tabla:

- `tipo_prueba`(**id_tipo_prueba**, nombre, categoria, unidad)
- `prueba_calidad`(**id_prueba**, id_recepcion, id_tipo_prueba, valor, aprobada)

## 4. Tercera forma normal (3FN)

**Regla:** está en 2FN y ningún atributo no clave depende de otro atributo no clave (no hay dependencias transitivas).

En `recepcion` hay dos cadenas de dependencia:

- id_recepcion → finca → municipio, documento_productor → nombre_productor
- id_recepcion → tanque → centro

Cada cadena se separa en sus propias tablas:

- `productor`(**id_productor**, documento, nombre, telefono)
- `finca`(**id_finca**, id_productor, nombre, municipio)
- `centro_acopio`(**id_centro**, nombre, municipio)
- `tanque`(**id_tanque**, id_centro, capacidad_litros)
- `recepcion`(**id_recepcion**, id_finca, id_tanque, id_ruta, fecha_hora_recepcion, litros, temp_llegada)

Por la misma razón, la ubicación de la bodega sale del inventario a la tabla `bodega`.

## 5. Forma normal de Boyce-Codd (FNBC)

**Regla:** está en 3FN y todo determinante es una llave candidata.

Se revisaron las tablas que tienen más de una llave candidata, que es donde suele fallar la FNBC:

| Tabla | Determinantes | ¿Son llaves candidatas? |
| --- | --- | --- |
| `inventario` | `id_inventario`; (`id_lote`, `id_bodega`) | Sí, las dos |
| `prueba_calidad` | `id_prueba`; (`id_recepcion`, `id_tipo_prueba`) | Sí, las dos |
| `ruta` | `id_ruta`; (`id_centro`, `nombre`) | Sí, las dos |
| `producto` | `id_producto`; (`nombre`, `presentacion`) | Sí, las dos |
| `productor`, `cliente`, `tipo_prueba`, `insumo`, `bodega` | La llave primaria y un campo único (`documento`, `nit`, `nombre`) | Sí |

No hay ningún determinante que no sea llave, así que el modelo cumple FNBC.

## 6. Verificación tabla por tabla

DF = dependencia funcional. En todas las tablas, la llave primaria determina el resto de atributos y no hay otras dependencias.

| Tabla | Dependencias funcionales | 1FN | 2FN | 3FN | FNBC |
| --- | --- | --- | --- | --- | --- |
| `productor` | id_productor → documento, nombre, telefono; documento → id_productor | ✔ | ✔ | ✔ | ✔ |
| `finca` | id_finca → id_productor, nombre, municipio | ✔ | ✔ | ✔ | ✔ |
| `centro_acopio` | id_centro → nombre, municipio; nombre → id_centro | ✔ | ✔ | ✔ | ✔ |
| `ruta` | id_ruta → id_centro, nombre; (id_centro, nombre) → id_ruta | ✔ | ✔ | ✔ | ✔ |
| `tanque` | id_tanque → id_centro, capacidad_litros | ✔ | ✔ | ✔ | ✔ |
| `recepcion` | id_recepcion → id_finca, id_tanque, id_ruta, fecha_hora_recepcion, litros, temp_llegada | ✔ | ✔ | ✔ | ✔ |
| `tipo_prueba` | id_tipo_prueba → nombre, categoria, unidad, limite_minimo, limite_maximo, norma; nombre → id_tipo_prueba | ✔ | ✔ | ✔ | ✔ |
| `prueba_calidad` | id_prueba → id_recepcion, id_tipo_prueba, valor, aprobada | ✔ | ✔ | ✔ | ✔ |
| `producto` | id_producto → nombre, presentacion | ✔ | ✔ | ✔ | ✔ |
| `lote_produccion` | id_lote → id_producto, fecha_produccion, cantidad, fecha_vencimiento | ✔ | ✔ | ✔ | ✔ |
| `lote_origen` | (id_lote, id_tanque, fecha_recepcion) → litros_usados | ✔ | ✔ | ✔ | ✔ |
| `insumo` | id_insumo → nombre, unidad | ✔ | ✔ | ✔ | ✔ |
| `lote_insumo` | (id_lote, id_insumo) → cantidad | ✔ | ✔ | ✔ | ✔ |
| `bodega` | id_bodega → nombre, ubicacion | ✔ | ✔ | ✔ | ✔ |
| `inventario` | id_inventario → id_lote, id_bodega, cantidad_disponible; (id_lote, id_bodega) → id_inventario | ✔ | ✔ | ✔ | ✔ |
| `cliente` | id_cliente → nit, nombre, ciudad, tipo; nit → id_cliente | ✔ | ✔ | ✔ | ✔ |
| `pedido` | id_pedido → id_cliente, fecha, estado | ✔ | ✔ | ✔ | ✔ |
| `detalle_pedido` | (id_pedido, id_lote) → cantidad, precio_unitario | ✔ | ✔ | ✔ | ✔ |

## 7. Decisiones que conviene defender

- **`fecha_vencimiento` se guarda en el lote.** Podría calcularse con la fecha de producción y la vida útil del producto. Se guarda porque la vida útil puede variar entre lotes (supuesto). Si las áreas confirman que es fija por producto, pasa a `producto` como `vida_util_dias`.
- **`precio_unitario` se guarda en el detalle del pedido.** No es una redundancia: guarda el precio del momento de la venta, que puede cambiar después.
- **`aprobada` se guarda en cada prueba**, aunque podría calcularse con el valor y los límites de `tipo_prueba`. Los límites legales pueden cambiar; guardar la decisión del laboratorio conserva el historial de lo que se aceptó en su momento. La vista `v_control_prueba_fuera_de_limite` detecta si alguna decisión no cuadra con los límites vigentes.
- **El productor no se guarda en la recepción.** Se obtiene a través de la finca; guardarlo dos veces sería una dependencia transitiva.
- **La consistencia entre ruta y tanque** (que sean del mismo centro) no se resuelve normalizando. Es una restricción de integridad que se implementará con un *trigger* o una validación.

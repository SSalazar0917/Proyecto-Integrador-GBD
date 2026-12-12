# Diccionario de datos

**Proyecto:** Lácteos del Valle S.A.S. · Modelado y Construcción de BD relacionales
**Equipo:** Sebastián Salazar y Luis Fernando Caicedo
**Fecha:** 12-dic-2026 · **Motor:** PostgreSQL 16 · **Esquema:** `lacteos`
**Fuente:** generado desde el catálogo de la base con [sql/06_diccionario_datos.sql](../sql/06_diccionario_datos.sql). Las descripciones son los comentarios (`COMMENT ON`) de [sql/01_esquema.sql](../sql/01_esquema.sql).

Convenciones: **PK** llave primaria · **UQ** valor único · **FK** llave foránea (todas con `ON DELETE RESTRICT`) · **CK** regla de validación · *identidad* = número generado por la base.

18 tablas y 74 columnas. Las reglas de validación (CK) de cada tabla se listan debajo de ella.

## Origen y recepción

### `productor`

Persona que entrega leche desde una o más fincas.

| Columna | Tipo | Nulo | Por defecto | Restricciones | Descripción |
| --- | --- | --- | --- | --- | --- |
| `id_productor` | integer | No | identidad (generado) | PK | Identificador generado por la base. |
| `documento` | varchar(20) | No | — | UQ | Documento de identidad o NIT del productor. Llave candidata. |
| `nombre` | varchar(120) | No | — | — | Nombre completo o razón social. |
| `telefono` | varchar(20) | Sí | — | — | Teléfono de contacto. Opcional. |

### `finca`

Unidad de producción de un productor.

| Columna | Tipo | Nulo | Por defecto | Restricciones | Descripción |
| --- | --- | --- | --- | --- | --- |
| `id_finca` | integer | No | identidad (generado) | PK | Identificador generado por la base. |
| `id_productor` | integer | No | — | FK → productor | Productor dueño de la finca. |
| `nombre` | varchar(100) | No | — | — | Nombre de la finca. |
| `municipio` | varchar(60) | No | — | — | Municipio donde está la finca. |

### `centro_acopio`

Lugar donde se recibe y almacena la leche cruda.

| Columna | Tipo | Nulo | Por defecto | Restricciones | Descripción |
| --- | --- | --- | --- | --- | --- |
| `id_centro` | integer | No | identidad (generado) | PK | Identificador generado por la base. |
| `nombre` | varchar(100) | No | — | UQ | Nombre del centro. Único. |
| `municipio` | varchar(60) | No | — | — | Municipio donde está el centro. |

### `ruta`

Ruta de recolección de leche organizada por un centro de acopio.

| Columna | Tipo | Nulo | Por defecto | Restricciones | Descripción |
| --- | --- | --- | --- | --- | --- |
| `id_ruta` | integer | No | identidad (generado) | PK | Identificador generado por la base. |
| `id_centro` | integer | No | — | UQ, FK → centro_acopio | Centro de acopio que organiza la ruta. |
| `nombre` | varchar(60) | No | — | UQ | Nombre de la ruta. Único dentro de cada centro. |

### `tanque`

Tanque de almacenamiento de leche cruda, con sensores IoT.

| Columna | Tipo | Nulo | Por defecto | Restricciones | Descripción |
| --- | --- | --- | --- | --- | --- |
| `id_tanque` | integer | No | identidad (generado) | PK | Identificador generado por la base. Parte de la llave de trazabilidad. |
| `id_centro` | integer | No | — | FK → centro_acopio | Centro de acopio donde está el tanque. |
| `capacidad_litros` | numeric(8,1) | No | — | CK | Capacidad máxima en litros. Mayor que 0. |

**Validaciones:** `ck_tanque_capacidad`: `capacidad_litros > 0`

### `recepcion`

Cada entrega de leche de una finca en un tanque.

| Columna | Tipo | Nulo | Por defecto | Restricciones | Descripción |
| --- | --- | --- | --- | --- | --- |
| `id_recepcion` | integer | No | identidad (generado) | PK | Identificador generado por la base. |
| `id_finca` | integer | No | — | FK → finca | Finca de origen de la leche. |
| `id_tanque` | integer | No | — | FK → tanque | Tanque donde se deposita la leche. |
| `id_ruta` | integer | No | — | FK → ruta | Ruta de recolección por la que llegó. |
| `fecha_hora_recepcion` | timestamptz | No | momento actual | — | Momento de la recepción, con zona horaria. Por defecto, el momento del registro. |
| `litros` | numeric(8,1) | No | — | CK | Litros recibidos. Mayor que 0. |
| `temp_llegada` | numeric(4,1) | No | — | CK | Temperatura de la leche al llegar, en °C. Entre -5 y 40 (supuesto). |

**Validaciones:** `ck_recepcion_temp`: `temp_llegada BETWEEN -5 AND 40`; `ck_recepcion_litros`: `litros > 0`

### `tipo_prueba`

Catálogo de pruebas de laboratorio con sus límites de aceptación.

| Columna | Tipo | Nulo | Por defecto | Restricciones | Descripción |
| --- | --- | --- | --- | --- | --- |
| `id_tipo_prueba` | integer | No | identidad (generado) | PK | Identificador generado por la base. |
| `nombre` | varchar(60) | No | — | UQ | Nombre de la prueba (grasa, mesófilos, densidad...). Único. |
| `categoria` | varchar(15) | No | — | CK | fisicoquimica o microbiologica. |
| `unidad` | varchar(25) | No | — | — | Unidad en que se expresa el resultado (%, UFC/ml, g/ml...). |
| `limite_minimo` | numeric(14,3) | Sí | — | CK | Valor mínimo aceptable. Nulo si la norma no fija mínimo. |
| `limite_maximo` | numeric(14,3) | Sí | — | CK | Valor máximo aceptable. Nulo si la norma no fija máximo. |
| `norma` | varchar(60) | Sí | — | — | Norma que fija los límites. Nulo si la prueba es solo informativa. |

**Validaciones:** `ck_tipo_prueba_limites`: `limite_minimo IS NULL OR limite_maximo IS NULL OR limite_minimo <= limite_maximo`; `ck_tipo_prueba_categoria`: `categoria IN ('fisicoquimica', 'microbiologica')`

### `prueba_calidad`

Resultado de una prueba de laboratorio sobre una recepción.

| Columna | Tipo | Nulo | Por defecto | Restricciones | Descripción |
| --- | --- | --- | --- | --- | --- |
| `id_prueba` | integer | No | identidad (generado) | PK | Identificador generado por la base. |
| `id_recepcion` | integer | No | — | UQ, FK → recepcion | Recepción analizada. |
| `id_tipo_prueba` | integer | No | — | UQ, FK → tipo_prueba | Tipo de prueba. Una sola prueba de cada tipo por recepción. |
| `valor` | numeric(14,3) | No | — | — | Valor medido, en la unidad del tipo de prueba. |
| `aprobada` | boolean | No | — | — | Decisión del laboratorio al momento del análisis. Se guarda porque los límites pueden cambiar con el tiempo. |

## Transformación e inventario

### `producto`

Derivado lácteo que fabrica la planta.

| Columna | Tipo | Nulo | Por defecto | Restricciones | Descripción |
| --- | --- | --- | --- | --- | --- |
| `id_producto` | integer | No | identidad (generado) | PK | Identificador generado por la base. |
| `nombre` | varchar(80) | No | — | UQ | Nombre del producto (leche entera, yogur, queso...). |
| `presentacion` | varchar(40) | No | — | UQ | Presentación comercial (bolsa 1 l, vaso 200 g...). |

### `lote_produccion`

Cantidad de un producto fabricada en una fecha.

| Columna | Tipo | Nulo | Por defecto | Restricciones | Descripción |
| --- | --- | --- | --- | --- | --- |
| `id_lote` | integer | No | identidad (generado) | PK | Identificador generado por la base. Parte de la llave de trazabilidad. |
| `id_producto` | integer | No | — | FK → producto | Producto fabricado. |
| `fecha_produccion` | date | No | fecha actual | CK | Fecha de fabricación. Por defecto, la fecha del registro. |
| `cantidad` | integer | No | — | CK | Unidades fabricadas. Mayor que 0. |
| `fecha_vencimiento` | date | No | — | CK | Fecha de vencimiento. Posterior a la de producción. |

**Validaciones:** `ck_lote_cantidad`: `cantidad > 0`; `ck_lote_vencimiento`: `fecha_vencimiento > fecha_produccion`

### `lote_origen`

Leche que usó cada lote, por tanque y fecha de recepción. Llave de trazabilidad (Lote, Tanque, Fecha).

| Columna | Tipo | Nulo | Por defecto | Restricciones | Descripción |
| --- | --- | --- | --- | --- | --- |
| `id_lote` | integer | No | — | PK, FK → lote_produccion | Lote que usó la leche. |
| `id_tanque` | integer | No | — | PK, FK → tanque | Tanque de donde salió la leche. |
| `fecha_recepcion` | date | No | — | PK | Fecha en que esa leche se recibió en el tanque. |
| `litros_usados` | numeric(8,1) | No | — | CK | Litros tomados de ese tanque y fecha. Mayor que 0. |

**Validaciones:** `ck_lote_origen_litros`: `litros_usados > 0`

### `insumo`

Catálogo de insumos de producción (cultivos, azúcar, empaques...).

| Columna | Tipo | Nulo | Por defecto | Restricciones | Descripción |
| --- | --- | --- | --- | --- | --- |
| `id_insumo` | integer | No | identidad (generado) | PK | Identificador generado por la base. |
| `nombre` | varchar(60) | No | — | UQ | Nombre del insumo. Único. |
| `unidad` | varchar(15) | No | — | — | Unidad de medida (kg, l, unidades...). |

### `lote_insumo`

Insumos que consumió cada lote.

| Columna | Tipo | Nulo | Por defecto | Restricciones | Descripción |
| --- | --- | --- | --- | --- | --- |
| `id_lote` | integer | No | — | PK, FK → lote_produccion | Lote que consumió el insumo. |
| `id_insumo` | integer | No | — | PK, FK → insumo | Insumo consumido. |
| `cantidad` | numeric(10,2) | No | — | CK | Cantidad consumida, en la unidad del insumo. Mayor que 0. |

**Validaciones:** `ck_lote_insumo_cantidad`: `cantidad > 0`

### `bodega`

Lugar de almacenamiento de producto terminado.

| Columna | Tipo | Nulo | Por defecto | Restricciones | Descripción |
| --- | --- | --- | --- | --- | --- |
| `id_bodega` | integer | No | identidad (generado) | PK | Identificador generado por la base. |
| `nombre` | varchar(60) | No | — | UQ | Nombre de la bodega. Único. |
| `ubicacion` | varchar(100) | No | — | — | Dirección o ubicación de la bodega. |

### `inventario`

Existencias de un lote en una bodega.

| Columna | Tipo | Nulo | Por defecto | Restricciones | Descripción |
| --- | --- | --- | --- | --- | --- |
| `id_inventario` | integer | No | identidad (generado) | PK | Identificador generado por la base. |
| `id_lote` | integer | No | — | UQ, FK → lote_produccion | Lote almacenado. |
| `id_bodega` | integer | No | — | UQ, FK → bodega | Bodega donde está. Un solo registro por lote y bodega. |
| `cantidad_disponible` | integer | No | 0 | CK | Unidades disponibles. No negativo; por defecto 0. |

**Validaciones:** `ck_inventario_cantidad`: `cantidad_disponible >= 0`

## Comercialización

### `cliente`

Supermercado o cliente institucional que compra productos.

| Columna | Tipo | Nulo | Por defecto | Restricciones | Descripción |
| --- | --- | --- | --- | --- | --- |
| `id_cliente` | integer | No | identidad (generado) | PK | Identificador generado por la base. |
| `nit` | varchar(15) | No | — | UQ | NIT del cliente. Llave candidata. |
| `nombre` | varchar(120) | No | — | — | Razón social. |
| `ciudad` | varchar(60) | No | — | — | Ciudad de entrega. |
| `tipo` | varchar(15) | No | — | CK | supermercado o institucional. |

**Validaciones:** `ck_cliente_tipo`: `tipo IN ('supermercado', 'institucional')`

### `pedido`

Solicitud de compra de un cliente.

| Columna | Tipo | Nulo | Por defecto | Restricciones | Descripción |
| --- | --- | --- | --- | --- | --- |
| `id_pedido` | integer | No | identidad (generado) | PK | Identificador generado por la base. |
| `id_cliente` | integer | No | — | FK → cliente | Cliente que hace el pedido. |
| `fecha` | date | No | fecha actual | — | Fecha del pedido. Por defecto, la fecha del registro. |
| `estado` | varchar(12) | No | 'registrado' | CK | registrado, despachado, entregado o cancelado (lista supuesta). Por defecto, registrado. |

**Validaciones:** `ck_pedido_estado`: `estado IN ('registrado', 'despachado', 'entregado', 'cancelado')`

### `detalle_pedido`

Lote y cantidad despachados en un pedido.

| Columna | Tipo | Nulo | Por defecto | Restricciones | Descripción |
| --- | --- | --- | --- | --- | --- |
| `id_pedido` | integer | No | — | PK, FK → pedido | Pedido al que pertenece la línea. |
| `id_lote` | integer | No | — | PK, FK → lote_produccion | Lote despachado. Permite la trazabilidad lote-cliente. |
| `cantidad` | integer | No | — | CK | Unidades despachadas. Mayor que 0. |
| `precio_unitario` | numeric(12,2) | No | — | CK | Precio por unidad al momento de la venta, en pesos. Mayor que 0. |

**Validaciones:** `ck_detalle_precio`: `precio_unitario > 0`; `ck_detalle_cantidad`: `cantidad > 0`

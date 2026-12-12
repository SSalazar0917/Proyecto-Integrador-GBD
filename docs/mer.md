# Modelo Entidad-Relación y esquema relacional

**Proyecto:** Plataforma de gestión y trazabilidad para la cadena láctea · Lácteos del Valle S.A.S.
**Equipo:** Sebastián Salazar y Luis Fernando Caicedo
**Asignatura:** Modelado y Construcción de BD relacionales
**Versión:** 2 (5-dic-2026). Esquema normalizado hasta FNBC. La versión 1 (28-nov) era el MER preliminar.
**Estado:** las cardinalidades dependen de reglas de negocio que aún están por validar con las áreas.

Documentos relacionados:

- [Levantamiento de datos y requerimientos (Notion)](https://app.notion.com/p/426d146f23ba81cebf46d550e8107d99)
- [Bitácora del proyecto (Notion)](https://app.notion.com/p/426d146f23ba80f78d81eb868d8f7481)
- [Análisis de normalización](normalizacion.md)
- [Criterios de integridad y calidad](calidad.md)
- [Dataset de tanques](dataset.md)
- [Diseño físico e implementación](diseno-fisico.md)
- [Diccionario de datos](diccionario-datos.md)
- [Bitácora](bitacora.md)

---

## 1. Pregunta que debe responder el modelo

> ¿Qué clientes recibieron productos del lote X y en qué condiciones de temperatura se almacenó la leche de ese lote?

La llave común de trazabilidad es **(Lote, Tanque, Fecha)**. La parte de clientes se responde en esta base relacional. La de temperatura sale de la base NoSQL de sensores, que se cruza con esta por tanque y fecha.

## 2. Cambios de la versión 2

| Cambio | Motivo |
| --- | --- |
| Nueva tabla `tipo_prueba` | La unidad y la categoría dependen del tipo de prueba, no de cada prueba (3FN) |
| Nueva tabla `bodega` | Los datos de la bodega se repetían en cada fila de inventario (3FN) |
| Nueva tabla `ruta` y `recepcion.id_ruta` | RF-02 y RF-03 piden registrar la ruta de cada recepción |
| Nuevas tablas `insumo` y `lote_insumo` | RF-05 pide registrar los insumos de cada lote (relación N:M) |
| Llaves únicas en `producto`, `inventario` y catálogos | Hacen explícitas las llaves candidatas (FNBC) |
| Límites legales en `tipo_prueba` (12-dic) | Cada prueba guarda su rango de aceptación según el Decreto 616 de 2006, ver [calidad.md](calidad.md#3-criterios-de-calidad-de-la-leche) |

## 3. Diagrama E-R

```mermaid
erDiagram
    PRODUCTOR ||--|{ FINCA : posee
    FINCA ||--o{ RECEPCION : entrega
    CENTRO_ACOPIO ||--|{ TANQUE : tiene
    CENTRO_ACOPIO ||--o{ RUTA : organiza
    RUTA ||--o{ RECEPCION : recoge
    TANQUE ||--o{ RECEPCION : recibe
    PRUEBA_CALIDAD }o--|| RECEPCION : analiza
    TIPO_PRUEBA ||--o{ PRUEBA_CALIDAD : clasifica
    TANQUE ||--o{ LOTE_ORIGEN : abastece
    LOTE_PRODUCCION ||--|{ LOTE_ORIGEN : usa
    LOTE_PRODUCCION }o--|| PRODUCTO : fabrica
    LOTE_PRODUCCION ||--o{ LOTE_INSUMO : consume
    LOTE_INSUMO }o--|| INSUMO : emplea
    INVENTARIO }o--|| LOTE_PRODUCCION : almacena
    BODEGA ||--o{ INVENTARIO : guarda
    DETALLE_PEDIDO }o--|| LOTE_PRODUCCION : despacha
    PEDIDO ||--|{ DETALLE_PEDIDO : contiene
    CLIENTE ||--o{ PEDIDO : realiza

    PRODUCTOR {
        int id_productor PK
        string documento UK
        string nombre
        string telefono
    }
    FINCA {
        int id_finca PK
        int id_productor FK
        string nombre
        string municipio
    }
    CENTRO_ACOPIO {
        int id_centro PK
        string nombre UK
        string municipio
    }
    RUTA {
        int id_ruta PK
        int id_centro FK
        string nombre
    }
    TANQUE {
        int id_tanque PK
        int id_centro FK
        decimal capacidad_litros
    }
    RECEPCION {
        int id_recepcion PK
        int id_finca FK
        int id_tanque FK
        int id_ruta FK
        datetime fecha_hora_recepcion
        decimal litros
        decimal temp_llegada
    }
    TIPO_PRUEBA {
        int id_tipo_prueba PK
        string nombre UK
        string categoria
        string unidad
        decimal limite_minimo
        decimal limite_maximo
        string norma
    }
    PRUEBA_CALIDAD {
        int id_prueba PK
        int id_recepcion FK
        int id_tipo_prueba FK
        decimal valor
        boolean aprobada
    }
    PRODUCTO {
        int id_producto PK
        string nombre
        string presentacion
    }
    LOTE_PRODUCCION {
        int id_lote PK
        int id_producto FK
        date fecha_produccion
        int cantidad
        date fecha_vencimiento
    }
    LOTE_ORIGEN {
        int id_lote PK, FK
        int id_tanque PK, FK
        date fecha_recepcion PK
        decimal litros_usados
    }
    INSUMO {
        int id_insumo PK
        string nombre UK
        string unidad
    }
    LOTE_INSUMO {
        int id_lote PK, FK
        int id_insumo PK, FK
        decimal cantidad
    }
    BODEGA {
        int id_bodega PK
        string nombre UK
        string ubicacion
    }
    INVENTARIO {
        int id_inventario PK
        int id_lote FK
        int id_bodega FK
        int cantidad_disponible
    }
    CLIENTE {
        int id_cliente PK
        string nit UK
        string nombre
        string ciudad
        string tipo
    }
    PEDIDO {
        int id_pedido PK
        int id_cliente FK
        date fecha
        string estado
    }
    DETALLE_PEDIDO {
        int id_pedido PK, FK
        int id_lote PK, FK
        int cantidad
        decimal precio_unitario
    }
```

| Bloque | Tablas |
| --- | --- |
| Origen y recepción | `productor`, `finca`, `centro_acopio`, `ruta`, `tanque`, `recepcion`, `tipo_prueba`, `prueba_calidad` |
| Transformación e inventario | `producto`, `lote_produccion`, `lote_origen`, `insumo`, `lote_insumo`, `bodega`, `inventario` |
| Comercialización | `cliente`, `pedido`, `detalle_pedido` |

## 4. Reglas que justifican cada relación

Solo RN-12 está confirmada por los documentos del curso. Las demás deben validarse con las áreas (issue #6).

| Relación | Cardinalidad | Regla | Estado |
| --- | --- | --- | --- |
| Productor – Finca | 1:N | RN-01: un productor tiene una o más fincas; cada finca es de un solo productor | Por validar |
| Finca – Recepción | 1:N | RN-02: cada recepción viene de una sola finca | Por validar |
| Tanque – Recepción | 1:N | RN-02: cada recepción se deposita en un solo tanque | Por validar |
| Centro de acopio – Tanque | 1:N | RN-03: cada tanque pertenece a un solo centro | Por validar |
| Centro de acopio – Ruta | 1:N | Cada ruta de recolección la organiza un solo centro (supuesto) | Por validar |
| Ruta – Recepción | 1:N | Cada recepción llega por una sola ruta (supuesto) | Por validar |
| Recepción – Prueba de calidad | 1:N | RN-05: toda recepción tiene al menos una prueba antes de usarse | Por validar |
| Tipo de prueba – Prueba de calidad | 1:N | Cada prueba es de un solo tipo | Por validar |
| Lote – Tanque | N:M (vía `lote_origen`) | RN-07: un lote usa leche de uno o más tanques y un tanque abastece varios lotes | Por validar |
| Producto – Lote | 1:N | RN-08: cada lote corresponde a un solo producto | Por validar |
| Lote – Insumo | N:M (vía `lote_insumo`) | Un lote usa varios insumos y un insumo se usa en varios lotes (supuesto) | Por validar |
| Lote – Inventario – Bodega | 1:N y 1:N | RN-11: el inventario se lleva por lote y bodega | Por validar |
| Pedido – Lote | N:M (vía `detalle_pedido`) | RN-10: un pedido incluye varios lotes y un lote va en varios pedidos | Por validar |
| Cliente – Pedido | 1:N | Un cliente realiza muchos pedidos; cada pedido es de un solo cliente | Por validar |
| Llave de trazabilidad | — | RN-12: (Lote, Tanque, Fecha) identifica el origen de la leche de cada lote | Confirmada |

## 5. Esquema relacional normalizado

- **1:N:** la llave foránea va en la tabla del lado N.
- **N:M:** tabla intermedia con las llaves de ambas entidades (`lote_origen`, `lote_insumo`, `detalle_pedido`).

| Tabla | Llave primaria | Llaves foráneas | Llaves candidatas (únicas) | Otros atributos |
| --- | --- | --- | --- | --- |
| `productor` | `id_productor` | — | `documento` | `nombre`, `telefono` |
| `finca` | `id_finca` | `id_productor` → `productor` | — | `nombre`, `municipio` |
| `centro_acopio` | `id_centro` | — | `nombre` | `municipio` |
| `ruta` | `id_ruta` | `id_centro` → `centro_acopio` | (`id_centro`, `nombre`) | — |
| `tanque` | `id_tanque` | `id_centro` → `centro_acopio` | — | `capacidad_litros` |
| `recepcion` | `id_recepcion` | `id_finca` → `finca`; `id_tanque` → `tanque`; `id_ruta` → `ruta` | — | `fecha_hora_recepcion`, `litros`, `temp_llegada` |
| `tipo_prueba` | `id_tipo_prueba` | — | `nombre` | `categoria`, `unidad`, `limite_minimo`, `limite_maximo`, `norma` |
| `prueba_calidad` | `id_prueba` | `id_recepcion` → `recepcion`; `id_tipo_prueba` → `tipo_prueba` | (`id_recepcion`, `id_tipo_prueba`) | `valor`, `aprobada` |
| `producto` | `id_producto` | — | (`nombre`, `presentacion`) | — |
| `lote_produccion` | `id_lote` | `id_producto` → `producto` | — | `fecha_produccion`, `cantidad`, `fecha_vencimiento` |
| `lote_origen` | (`id_lote`, `id_tanque`, `fecha_recepcion`) | `id_lote` → `lote_produccion`; `id_tanque` → `tanque` | — | `litros_usados` |
| `insumo` | `id_insumo` | — | `nombre` | `unidad` |
| `lote_insumo` | (`id_lote`, `id_insumo`) | `id_lote` → `lote_produccion`; `id_insumo` → `insumo` | — | `cantidad` |
| `bodega` | `id_bodega` | — | `nombre` | `ubicacion` |
| `inventario` | `id_inventario` | `id_lote` → `lote_produccion`; `id_bodega` → `bodega` | (`id_lote`, `id_bodega`) | `cantidad_disponible` |
| `cliente` | `id_cliente` | — | `nit` | `nombre`, `ciudad`, `tipo` |
| `pedido` | `id_pedido` | `id_cliente` → `cliente` | — | `fecha`, `estado` |
| `detalle_pedido` | (`id_pedido`, `id_lote`) | `id_pedido` → `pedido`; `id_lote` → `lote_produccion` | — | `cantidad`, `precio_unitario` |

**Cómo se reconstruye el origen de un lote:** `lote_origen` da el tanque y la fecha. Las recepciones de ese tanque en esa fecha dan las fincas, y de ahí los productores.

### Restricciones de integridad

Resumen. El detalle (política de borrado, reglas de negocio y criterios de calidad DAMA) está en [calidad.md](calidad.md).

| Tipo | Restricción |
| --- | --- |
| Entidad | Toda llave primaria es única y no nula |
| Referencial | Toda llave foránea apunta a una fila existente de la tabla referenciada |
| Unicidad | Las llaves candidatas de la tabla anterior no se repiten |
| Dominio | `litros`, `capacidad_litros`, `litros_usados`, `cantidad` y `precio_unitario` mayores que 0 |
| Dominio | `cantidad_disponible` mayor o igual que 0 |
| Dominio | `fecha_vencimiento` posterior a `fecha_produccion` |
| Dominio | `tipo_prueba.categoria` en (fisicoquímica, microbiológica); `pedido.estado` en una lista cerrada por definir |
| Consistencia | La ruta y el tanque de una recepción pertenecen al mismo centro de acopio |

## 6. Pendientes

- [ ] Validar las reglas de negocio con las áreas (#6)
- [ ] Confirmar con el dataset si los resultados de laboratorio alimentan `prueba_calidad` (#8, ver [dataset.md](dataset.md))

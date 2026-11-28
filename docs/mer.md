# Modelo Entidad-Relación y esquema relacional preliminar

**Proyecto:** Plataforma de gestión y trazabilidad para la cadena láctea · Lácteos del Valle S.A.S.
**Asignatura:** Modelado y Construcción de BD relacionales
**Sesión:** 28-nov-2026 (requerimientos, modelo E-R y acercamiento al modelo relacional)
**Estado:** borrador. Las cardinalidades dependen de reglas de negocio que aún están por validar.

Documentos relacionados:

- [Levantamiento de datos y requerimientos (Notion)](https://app.notion.com/p/426d146f23ba81cebf46d550e8107d99)
- [Bitácora del proyecto (Notion)](https://app.notion.com/p/426d146f23ba80f78d81eb868d8f7481)
- [Diagrama E-R](#2-diagrama-e-r) (Mermaid, en este mismo archivo)

---

## 1. Pregunta que debe responder el modelo

> ¿Qué clientes recibieron productos del lote X y en qué condiciones de temperatura se almacenó la leche de ese lote?

La llave común de trazabilidad es **(Lote, Tanque, Fecha)**. La parte de clientes se responde en esta base relacional. La parte de temperatura sale de la base NoSQL de sensores, que se cruza con esta por tanque y fecha.

## 2. Diagrama E-R

```mermaid
erDiagram
    PRODUCTOR ||--|{ FINCA : posee
    FINCA ||--o{ RECEPCION : entrega
    CENTRO_ACOPIO ||--|{ TANQUE : tiene
    TANQUE ||--o{ RECEPCION : recibe
    RECEPCION ||--o{ PRUEBA_CALIDAD : "se analiza en"
    TANQUE ||--o{ LOTE_ORIGEN : abastece
    LOTE_PRODUCCION ||--|{ LOTE_ORIGEN : usa
    PRODUCTO ||--o{ LOTE_PRODUCCION : "se fabrica en"
    LOTE_PRODUCCION ||--o{ INVENTARIO : "se almacena en"
    LOTE_PRODUCCION ||--o{ DETALLE_PEDIDO : "se despacha en"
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
        string nombre
        string municipio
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
        datetime fecha_hora_recepcion
        decimal litros
        decimal temp_llegada
    }
    PRUEBA_CALIDAD {
        int id_prueba PK
        int id_recepcion FK
        string tipo_prueba
        decimal valor
        boolean aprobada
    }
    LOTE_ORIGEN {
        int id_lote PK, FK
        int id_tanque PK, FK
        date fecha_recepcion PK
        decimal litros_usados
    }
    LOTE_PRODUCCION {
        int id_lote PK
        int id_producto FK
        date fecha_produccion
        int cantidad
        date fecha_vencimiento
    }
    PRODUCTO {
        int id_producto PK
        string nombre
        string presentacion
    }
    INVENTARIO {
        int id_inventario PK
        int id_lote FK
        string bodega
        int cantidad_disponible
    }
    CLIENTE {
        int id_cliente PK
        string nit UK
        string nombre
        string ciudad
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

Las entidades se agrupan en tres bloques, como en la presentación del curso:

| Bloque | Entidades |
| --- | --- |
| Origen y recepción | Productor, Finca, Centro de acopio, Tanque, Recepción, Prueba de calidad |
| Transformación e inventario | Producto, Lote de producción, Lote-origen, Inventario |
| Comercialización | Cliente, Pedido, Detalle de pedido |

## 3. Reglas que justifican cada relación

Cada relación se apoya en una regla de negocio del levantamiento de requerimientos. Solo RN-12 está confirmada por los documentos del curso; las demás deben validarse con la evidencia de las áreas antes del 5-dic.

| Relación | Cardinalidad | Regla | Estado |
| --- | --- | --- | --- |
| Productor – Finca | 1:N | RN-01: un productor tiene una o más fincas; cada finca es de un solo productor | Por validar |
| Finca – Recepción | 1:N | RN-02: cada recepción viene de una sola finca | Por validar |
| Tanque – Recepción | 1:N | RN-02: cada recepción se deposita en un solo tanque | Por validar |
| Centro de acopio – Tanque | 1:N | RN-03: cada tanque pertenece a un solo centro | Por validar |
| Recepción – Prueba de calidad | 1:N | RN-05: toda recepción tiene al menos una prueba antes de usarse | Por validar |
| Lote de producción – Tanque | N:M (vía Lote-origen) | RN-07: un lote usa leche de uno o más tanques y un tanque abastece varios lotes | Por validar |
| Producto – Lote de producción | 1:N | RN-08: cada lote corresponde a un solo producto | Por validar |
| Lote de producción – Inventario | 1:N | RN-11: el inventario se lleva por lote y bodega | Por validar |
| Pedido – Lote de producción | N:M (vía Detalle de pedido) | RN-10: un pedido puede incluir varios lotes y un lote ir en varios pedidos | Por validar |
| Cliente – Pedido | 1:N | Un cliente realiza muchos pedidos; cada pedido es de un solo cliente | Por validar |
| Lote-origen (llave) | — | RN-12: (Lote, Tanque, Fecha) identifica el origen de la leche de cada lote | Confirmada |

## 4. Esquema relacional preliminar

Reglas de mapeo aplicadas (sesión del 5-dic):

- **1:N:** la llave foránea va en la tabla del lado N (por ejemplo, `id_cliente` en `pedido`).
- **N:M:** se crea una tabla intermedia con las llaves foráneas de ambas entidades (`lote_origen` y `detalle_pedido`).

| Tabla | Llave primaria | Llaves foráneas | Otros atributos |
| --- | --- | --- | --- |
| `productor` | `id_productor` | — | `documento` (única), `nombre`, `telefono` |
| `finca` | `id_finca` | `id_productor` → `productor` | `nombre`, `municipio` |
| `centro_acopio` | `id_centro` | — | `nombre`, `municipio` |
| `tanque` | `id_tanque` | `id_centro` → `centro_acopio` | `capacidad_litros` |
| `recepcion` | `id_recepcion` | `id_finca` → `finca`; `id_tanque` → `tanque` | `fecha_hora_recepcion`, `litros`, `temp_llegada` |
| `prueba_calidad` | `id_prueba` | `id_recepcion` → `recepcion` | `tipo_prueba`, `valor`, `aprobada` |
| `producto` | `id_producto` | — | `nombre`, `presentacion` |
| `lote_produccion` | `id_lote` | `id_producto` → `producto` | `fecha_produccion`, `cantidad`, `fecha_vencimiento` |
| `lote_origen` | (`id_lote`, `id_tanque`, `fecha_recepcion`) | `id_lote` → `lote_produccion`; `id_tanque` → `tanque` | `litros_usados` |
| `inventario` | `id_inventario` | `id_lote` → `lote_produccion` | `bodega`, `cantidad_disponible` |
| `cliente` | `id_cliente` | — | `nit` (única), `nombre`, `ciudad` |
| `pedido` | `id_pedido` | `id_cliente` → `cliente` | `fecha`, `estado` |
| `detalle_pedido` | (`id_pedido`, `id_lote`) | `id_pedido` → `pedido`; `id_lote` → `lote_produccion` | `cantidad`, `precio_unitario` |

**Llaves candidatas:** `productor.documento` y `cliente.nit`, además de las llaves primarias.

**Cómo se reconstruye el origen de un lote:** `lote_origen` da el tanque y la fecha. Las recepciones de ese tanque en esa fecha (`recepcion.id_tanque` y la fecha de `fecha_hora_recepcion`) dan las fincas, y de ahí los productores.

### Restricciones de integridad preliminares

| Tipo | Restricción |
| --- | --- |
| Entidad | Toda llave primaria es única y no nula |
| Referencial | Toda llave foránea apunta a una fila existente de la tabla referenciada |
| Dominio | `litros`, `capacidad_litros`, `litros_usados`, `cantidad` y `precio_unitario` mayores que 0 |
| Dominio | `cantidad_disponible` mayor o igual que 0 |
| Dominio | `fecha_vencimiento` posterior a `fecha_produccion` |
| Dominio | `pedido.estado` dentro de una lista cerrada (por definir) |

## 5. Pendientes para el 5-dic

- [ ] Validar las reglas RN-01 a RN-13 y ajustar cardinalidades (#6)
- [ ] Separar catálogos: tipo de prueba, bodega y, si aplica, ruta e insumo
- [ ] Revisar dependencias y normalizar hasta FNBC (#7)
- [ ] Decidir si los resultados de laboratorio del dataset alimentan `prueba_calidad` (#8)

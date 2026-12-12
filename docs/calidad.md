# Criterios de integridad y calidad de datos

**Proyecto:** Lácteos del Valle S.A.S. · Modelado y Construcción de BD relacionales
**Equipo:** Sebastián Salazar y Luis Fernando Caicedo
**Fecha:** 8-dic-2026 (TID-A2); actualizado el 12-dic con los criterios de calidad de la leche
**Marco:** dimensiones de calidad de DAMA-DMBOK
**Base:** el [esquema relacional normalizado](mer.md#5-esquema-relacional-normalizado) de 18 tablas.

Los rangos y umbrales marcados como *supuesto* se ajustan cuando las áreas los confirmen.

---

## 1. Criterios de integridad

### 1.1 Integridad de entidad

Toda tabla tiene llave primaria única y no nula. Las llaves de las entidades son identificadores generados por la base (no cambian nunca). Las tablas intermedias usan llave compuesta:

| Tabla | Llave compuesta |
| --- | --- |
| `lote_origen` | (`id_lote`, `id_tanque`, `fecha_recepcion`) |
| `lote_insumo` | (`id_lote`, `id_insumo`) |
| `detalle_pedido` | (`id_pedido`, `id_lote`) |

### 1.2 Integridad referencial

Toda llave foránea apunta a una fila que existe. La política al borrar es **RESTRICT en todas las relaciones**: no se puede borrar un registro que otro usa. La trazabilidad depende del historial completo, así que nada se borra en cascada.

| Si se intenta borrar… | Se impide mientras exista… |
| --- | --- |
| Un productor | Alguna de sus fincas |
| Una finca, un tanque o una ruta | Alguna recepción que los use |
| Una recepción | Alguna prueba de calidad suya |
| Un lote | Su origen, sus insumos, su inventario o algún pedido que lo incluya |
| Un cliente | Algún pedido suyo |
| Un registro de catálogo (`tipo_prueba`, `bodega`, `insumo`, `producto`) | Algún registro que lo use |

Como las llaves primarias no cambian, no se necesita actualización en cascada.

### 1.3 Integridad de dominio

| Tabla | Campo | Regla |
| --- | --- | --- |
| `recepcion` | `litros` | Mayor que 0 |
| `recepcion` | `temp_llegada` | Entre -5 y 40 °C (*supuesto*: valores fuera de ese rango indican error de captura; por encima de 4 °C se genera una alerta) |
| `tanque` | `capacidad_litros` | Mayor que 0 |
| `tipo_prueba` | `categoria` | Fisicoquímica o microbiológica |
| `tipo_prueba` | `limite_minimo`, `limite_maximo` | El mínimo no puede superar al máximo |
| `prueba_calidad` | `aprobada` | Verdadero o falso, nunca nulo |
| `lote_produccion` | `cantidad` | Mayor que 0 |
| `lote_produccion` | `fecha_vencimiento` | Posterior a `fecha_produccion` |
| `lote_origen` | `litros_usados` | Mayor que 0 |
| `lote_insumo` | `cantidad` | Mayor que 0 |
| `inventario` | `cantidad_disponible` | Mayor o igual que 0 |
| `pedido` | `estado` | Registrado, despachado, entregado o cancelado (*supuesto*) |
| `detalle_pedido` | `cantidad`, `precio_unitario` | Mayores que 0 |

### 1.4 Integridad de negocio

Son reglas que cruzan varias tablas. No se resuelven con la estructura del esquema, sino con validaciones o *triggers*:

| Regla | De dónde sale |
| --- | --- |
| La ruta y el tanque de una recepción pertenecen al mismo centro de acopio | Modelo |
| Los litros que un lote toma de un tanque en una fecha no superan los litros recibidos en ese tanque y esa fecha | RN-07, RN-12 |
| Un lote no se despacha si alguna recepción de su leche no tiene pruebas o tiene una prueba no aprobada | RN-09 |
| No se despacha un lote vencido | RN-13 |
| Lo producido en un lote es mayor o igual que su inventario más lo despachado | RN-11 |

## 2. Criterios de calidad (dimensiones DAMA)

| Dimensión | Qué significa aquí | Regla de control | Meta |
| --- | --- | --- | --- |
| **Exactitud** | Los datos reflejan lo que pasó en la realidad | La temperatura de llegada coincide con la lectura del sensor del tanque a esa hora (±1 °C, *supuesto*); ninguna prueba aprobada está fuera de los límites legales | 95 % de las recepciones; 0 pruebas fuera de límite |
| **Completitud** | Están todos los datos obligatorios | Toda recepción tiene finca, tanque, ruta, fecha, litros y al menos una prueba; todo lote tiene origen | 100 % |
| **Consistencia** | Los datos no se contradicen entre tablas | Litros usados ≤ litros recibidos; producido ≥ inventario + despachado | 0 casos fuera de regla |
| **Actualidad** | Los datos se registran a tiempo | La recepción se registra el mismo día; las lecturas de sensores, en menos de 5 minutos (*supuesto*) | 100 % el mismo día |
| **Validez** | Los valores cumplen formato y dominio | Reglas de dominio de la sección 1.3; NIT y documento con formato válido | 100 % |
| **Unicidad** | No hay registros duplicados | Documento del productor, NIT del cliente, (lote, bodega) en inventario y nombres de catálogos son únicos | 0 duplicados |

## 3. Criterios de calidad de la leche

Además de la calidad de los **datos**, la base guarda la calidad de la **leche**. Los límites de aceptación no son supuestos: salen de la norma colombiana y quedan registrados en la tabla `tipo_prueba` (columnas `limite_minimo`, `limite_maximo` y `norma`).

| Prueba | Unidad | Límite | Norma |
| --- | --- | --- | --- |
| Grasa | % m/v | mínimo 3,00 | Decreto 616 de 2006 |
| Proteína | % m/v | mínimo 2,90 | Decreto 1880 de 2011 |
| Extracto seco total | % m/m | mínimo 11,30 | Decreto 616 de 2006 |
| Densidad a 15 °C | g/ml | entre 1,030 y 1,033 | Decreto 616 de 2006 |
| Acidez | % ácido láctico | entre 0,13 y 0,17 | Decreto 616 de 2006 |
| Recuento de mesófilos aerobios | UFC/ml | menos de 700.000 | Decreto 616 de 2006 |
| Inhibidores (antibióticos) | presencia | ausencia | Decreto 616 de 2006 |
| Células somáticas | cél/ml | sin límite legal; informativa | — |
| Urea | mg/dl | sin límite legal; informativa | — |

**Fuente:** Ministerio de Salud y Protección Social, *Perfil sanitario nacional de leche cruda*, tabla 2 (características de la leche cruda según el Decreto 616 de 2006).

Cómo se usan en la base:

- **Una recepción se acepta solo si pasa todas sus pruebas** con límite. Una sola prueba fuera de rango la rechaza.
- **Temperatura:** la leche cruda debe enfriarse lo antes posible a 4 °C. La vista `v_control_recepcion_caliente` alerta cuando una recepción llega por encima de 4 °C.
- **Exactitud de las decisiones:** la vista `v_control_prueba_fuera_de_limite` detecta pruebas marcadas como aprobadas con un valor fuera de los límites.

## 4. Consultas de control

Se ejecutan periódicamente; una consulta que devuelve filas indica un problema de calidad. En la base quedaron implementadas como vistas `v_control_*` (ver [sql/03_vistas.sql](../sql/03_vistas.sql)).

**Completitud: recepciones sin prueba de calidad**

```sql
SELECT r.id_recepcion
FROM recepcion r
LEFT JOIN prueba_calidad p ON p.id_recepcion = r.id_recepcion
WHERE p.id_prueba IS NULL;
```

**Completitud: lotes sin origen registrado**

```sql
SELECT l.id_lote
FROM lote_produccion l
LEFT JOIN lote_origen o ON o.id_lote = l.id_lote
WHERE o.id_lote IS NULL;
```

**Consistencia: lotes que usan más leche de la recibida en el tanque ese día**

```sql
WITH usados AS (
  SELECT id_tanque, fecha_recepcion, SUM(litros_usados) AS litros_usados
  FROM lote_origen
  GROUP BY id_tanque, fecha_recepcion
),
recibidos AS (
  SELECT id_tanque, CAST(fecha_hora_recepcion AS DATE) AS fecha, SUM(litros) AS litros_recibidos
  FROM recepcion
  GROUP BY id_tanque, CAST(fecha_hora_recepcion AS DATE)
)
SELECT u.id_tanque, u.fecha_recepcion, u.litros_usados,
       COALESCE(r.litros_recibidos, 0) AS litros_recibidos
FROM usados u
LEFT JOIN recibidos r ON r.id_tanque = u.id_tanque AND r.fecha = u.fecha_recepcion
WHERE u.litros_usados > COALESCE(r.litros_recibidos, 0);
```

**Integridad de negocio: lotes despachados con leche no aprobada**

Una recepción cuenta como aprobada solo si pasa **todas** sus pruebas. Esta consulta encuentra los lotes despachados que usaron leche de una recepción sin pruebas o con alguna prueba rechazada:

```sql
SELECT DISTINCT d.id_lote, r.id_recepcion
FROM detalle_pedido d
JOIN lote_origen o ON o.id_lote = d.id_lote
JOIN recepcion r  ON r.id_tanque = o.id_tanque
                 AND CAST(r.fecha_hora_recepcion AS DATE) = o.fecha_recepcion
WHERE NOT EXISTS (SELECT 1 FROM prueba_calidad p WHERE p.id_recepcion = r.id_recepcion)
   OR EXISTS     (SELECT 1 FROM prueba_calidad p WHERE p.id_recepcion = r.id_recepcion AND NOT p.aprobada);
```

## 5. Responsables (gobierno de datos)

Cada área responde por la calidad de los datos que registra, según la [matriz actores × entidades](https://app.notion.com/p/426d146f23ba81cebf46d550e8107d99):

| Área | Responde por |
| --- | --- |
| Acopio | Productores, fincas, rutas, tanques y recepciones |
| Laboratorio | Tipos de prueba y pruebas de calidad |
| Planta | Productos, lotes, origen e insumos |
| Bodega | Bodegas e inventario |
| Comercial | Clientes, pedidos y detalle |
| TI | Que las reglas y consultas de control se ejecuten |

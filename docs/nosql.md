# Base NoSQL: lecturas de los tanques

**Proyecto:** Lácteos del Valle S.A.S. · Modelado de BD no relacionales
**Equipo:** Sebastián Salazar y Luis Fernando Caicedo
**Sesión:** 19-dic-2026
**Motor:** MongoDB 9.0 · **Base:** `lacteos` · **Colección:** `lecturas_tanque` (time-series)
**Resultado:** la segunda mitad de la pregunta guía (a qué temperatura se almacenó la leche del lote X) ya se responde, por ahora con lecturas **sintéticas**.

| Archivo | Contenido |
| --- | --- |
| [nosql/01_crear_coleccion.js](../nosql/01_crear_coleccion.js) | Crea la colección time-series y su índice (mongosh) |
| [nosql/generar_lecturas.py](../nosql/generar_lecturas.py) | Genera las lecturas sintéticas con semilla fija |
| [nosql/lecturas_tanque_sinteticas.json](../nosql/lecturas_tanque_sinteticas.json) | 576 lecturas listas para importar en Compass |
| [nosql/02_temperatura_lote.js](../nosql/02_temperatura_lote.js) | Agregación de RF-12: temperatura de almacenamiento de un lote |

---

## 1. Por qué una colección time-series

Las lecturas de los sensores son mediciones con fecha y hora que llegan a alta frecuencia y casi nunca se modifican (RF-09, RNF-04). MongoDB agrupa este tipo de colección por tanque y por intervalo de tiempo, lo que reduce el espacio y acelera las consultas por rango de fechas. Esa es justo la consulta de la trazabilidad: lecturas de un tanque en un día.

| Opción | Valor | Por qué |
| --- | --- | --- |
| `timeField` | `ts` | Fecha y hora de la lectura, guardada en UTC |
| `metaField` | `meta` | Datos que no cambian entre lecturas del mismo tanque: `id_tanque`, `id_centro`, `origen` |
| `granularity` | `minutes` | Las lecturas llegan cada pocos minutos |
| Índice | `{ "meta.id_tanque": 1, ts: 1 }` | Filtrar por tanque y rango de fechas (lo crea `01_crear_coleccion.js`) |

## 2. Estructura de un documento

```json
{
  "ts": { "$date": "2026-12-10T11:15:00Z" },
  "meta": { "id_tanque": 1, "id_centro": 1, "origen": "sintetico" },
  "temp_leche_c": 3.71,
  "agitador": true
}
```

`id_tanque` e `id_centro` son los mismos identificadores de la base relacional. Así se cruzan las dos bases con la llave (Lote, Tanque, Fecha) (RN-12, RNF-03).

## 3. Lecturas sintéticas

**Hecho:** la temperatura y la humedad del dataset de Mendeley son ambientales y diarias (AEMET), no lecturas del tanque ([dataset.md](dataset.md)). Las columnas de los sensores del tanque aún no se han revisado (SCRUM-16).

**Decisión:** mientras tanto, las lecturas se generan con un script y **cada documento lleva `meta.origen = "sintetico"`**, para que nunca se confundan con datos reales.

**Supuestos del generador** (todos del equipo, no del caso):

- Una lectura cada 15 minutos por tanque, para los tanques 1, 2 y 3, el 10 y el 11 de diciembre de 2026 en hora de Colombia.
- La leche se mantiene cerca de 3,6 °C, con una variación pequeña.
- Cada recepción de [04_datos_prueba.sql](../sql/04_datos_prueba.sql) calienta el tanque según su temperatura de llegada, y el efecto se disipa en una hora. Por eso la recepción 6, que llegó a 6,8 °C, deja el tanque 2 por encima de 4 °C la mañana del 11-dic.
- El agitador se enciende 30 minutos después de cada recepción y 5 minutos al inicio de cada hora.

## 4. Cómo se responde la pregunta guía

1. **PostgreSQL** ([07_consultas.sql](../sql/07_consultas.sql), consulta C1): qué clientes recibieron el lote.
2. **PostgreSQL** (C3): de qué tanques y fechas salió su leche, con la ventana de ese día en UTC.
3. **MongoDB** ([02_temperatura_lote.js](../nosql/02_temperatura_lote.js)): temperatura mínima, máxima y promedio de esos tanques en esas ventanas, y el porcentaje de lecturas por encima de 4 °C (Decreto 616 de 2006, [calidad.md](calidad.md)).

**Lote 1:** lo recibieron Supermercado de prueba A (Cali, 600 unidades) y Supermercado de prueba B (Palmira, 400). Su leche salió de los tanques 1 y 2 el 10-dic-2026:

| Tanque | Lecturas | Mín | Máx | Promedio | Sobre 4 °C |
| --- | --- | --- | --- | --- | --- |
| 1 | 96 | 3,38 °C | 4,02 °C | 3,63 °C | 1 % |
| 2 | 96 | 3,40 °C | 3,84 °C | 3,60 °C | 0 % |

Todas las lecturas son sintéticas.

**Supuesto por validar (SCRUM-35):** la ventana de almacenamiento es el día de la recepción en hora de Colombia, que es la Fecha de la llave. Hay que confirmar si debe extenderse hasta la fecha de producción del lote.

## 5. Cómo montarlo

**En Compass:**

1. Conectar a `localhost:27017`.
2. Con el **+** junto a la conexión, crear la base `lacteos` y la colección `lecturas_tanque`. Marcar **Time-Series** con `timeField: ts`, `metaField: meta` y granularidad `minutes`.
3. En la colección, **Import data** → `nosql/lecturas_tanque_sinteticas.json`.
4. En **Aggregations**, modo **Text**, pegar el arreglo de etapas de `02_temperatura_lote.js`.

**En mongosh:** ejecutar `01_crear_coleccion.js` e importar el JSON con `mongoimport --db lacteos --collection lecturas_tanque --jsonArray --file nosql/lecturas_tanque_sinteticas.json`.

## 6. Pendiente

- [ ] Reemplazar las lecturas sintéticas por las del dataset cuando se revisen sus CSV (SCRUM-16), adaptando cada finca del dataset como un tanque.
- [ ] Definir la ventana de almacenamiento (SCRUM-35).

# Bitácora del proyecto

Registro por sesión de clase. La misma bitácora se lleva en [Notion](https://app.notion.com/p/426d146f23ba80f78d81eb868d8f7481) y las tareas se gestionan en Jira (proyecto SCRUM).

---

## Sesión 2 · 5-dic-2026 · Diseño y normalización

**Visto en clase:** paso del modelo entidad-relación al relacional, dependencias funcionales, anomalías y formas normales.
**Asignado:** TID-A2. Transformar el MER al modelo relacional; analizar dependencias, anomalías y formas normales; establecer criterios de integridad y calidad. **Entrega: 11-dic-2026**, con el esquema relacional normalizado y su justificación técnica.

### Trabajo realizado

| Fecha | Qué se hizo | Documento | Jira |
| --- | --- | --- | --- |
| 5-dic | Normalización de 1FN a FNBC; esquema v2 con 18 tablas | [mer.md](mer.md), [normalizacion.md](normalizacion.md) | SCRUM-15 |
| 5-dic | Ficha del dataset de tanques y hallazgos que afectan el diseño | [dataset.md](dataset.md) | SCRUM-16 |
| 5-dic | Preguntas para validar las reglas de negocio con cada área | — | SCRUM-14 |
| 8-dic | Criterios de integridad y calidad según las dimensiones DAMA | [calidad.md](calidad.md) | SCRUM-21 |
| 8-dic | Jira retomado como herramienta oficial; bitácora en GitHub | este archivo | SCRUM-22 |
| 8-dic | Relaciones del MER nombradas con un solo verbo (observación de la profesora) | [mer.md](mer.md) | SCRUM-23 |

### Observaciones de la profesora

- Las relaciones del MER se nombran con verbos, no con frases. Corregido el 8-dic.
- Algo de las tablas no le cuadra; no quedó claro qué. Queda pendiente aclararlo.

### Hallazgos

- La temperatura y la humedad ambiente del dataset son diarias y vienen de una estación meteorológica, no de sensores del tanque.
- Los resultados de laboratorio del dataset encajan en `tipo_prueba` y `prueba_calidad`.
- Ruta, insumo, bodega y tipo de prueba pasaron de atributos a entidades al normalizar.
- Las reglas que cruzan varias tablas (por ejemplo, no despachar un lote sin prueba aprobada) no se resuelven normalizando: necesitan validaciones o *triggers*.

### Estado del TID-A2

- [x] Modelo relacional (mer.md, sección 5)
- [x] Dependencias, anomalías y formas normales (normalizacion.md)
- [x] Criterios de integridad y calidad (calidad.md)
- [ ] Entrega el 11-dic (SCRUM-20)

### Pendientes

- [ ] Aclarar con la profesora qué no le cuadra de las tablas (SCRUM-24)
- [ ] Validar las reglas de negocio con las áreas (SCRUM-14)
- [ ] Descargar los CSV del dataset y anotar columnas (SCRUM-16)
- [ ] Confirmar la fecha de sustentación (SCRUM-17)

---

## Sesión 1 · 28-nov-2026 · Requerimientos y modelo E-R

**Visto en clase:** presentación del caso Lácteos del Valle S.A.S., requerimientos y actores, modelo entidad-relación y acercamiento al modelo relacional.
**Asignado:** TID-A1. Documentar el contexto, actores y necesidades; identificar entidades, atributos y relaciones; elaborar el MER preliminar y actualizar la bitácora. **Entrega: 4-dic-2026.**

### Trabajo realizado

| Qué se hizo | Documento | Jira |
| --- | --- | --- |
| Análisis del caso; hechos y supuestos | [Levantamiento (Notion)](https://app.notion.com/p/426d146f23ba81cebf46d550e8107d99) | SCRUM-9 |
| Levantamiento de datos y requerimientos: 10 actores, 13 RF, 8 RNF, 13 reglas | [Levantamiento (Notion)](https://app.notion.com/p/426d146f23ba81cebf46d550e8107d99) | SCRUM-10 |
| 13 entidades candidatas y matriz actores × entidades | [Levantamiento (Notion)](https://app.notion.com/p/426d146f23ba81cebf46d550e8107d99) | SCRUM-18 |
| MER preliminar y esquema relacional preliminar | [mer.md](mer.md) | SCRUM-11, SCRUM-19 |
| Notion, Jira y repositorio configurados | — | SCRUM-12 |
| TID-A1 completo | — | SCRUM-13 |

### Hallazgos

- La trazabilidad depende de la tabla intermedia `lote_origen` (lote + tanque + fecha) y de que el detalle de pedido apunte al lote.
- La temperatura de almacenamiento sale de la base NoSQL de sensores y se cruza con la relacional por tanque y fecha.

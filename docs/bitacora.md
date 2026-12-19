# Bitácora del proyecto

**Equipo:** Sebastián Salazar y Luis Fernando Caicedo.

Registro por sesión de clase. La misma bitácora se lleva en [Notion](https://app.notion.com/p/426d146f23ba80f78d81eb868d8f7481) y las tareas se gestionan en Jira (proyecto SCRUM).

---

## Sesión 4 · 19-dic-2026 · Consultas SQL y base NoSQL

**Según el cronograma:** desarrollar consultas SQL.
**Asignado:** «Guía práctica de laboratorio SQL: implementación en PostgreSQL» (Momentos 1 a 4 y Actividades 1 a 3). La docente indicó que los comandos son ejemplos y que se guarde el desarrollo en un documento por si hay que entregarlo.

### Trabajo realizado

| Qué se hizo | Documento | Jira |
| --- | --- | --- |
| PostgreSQL 16 instalado en el PC del equipo; base montada con `montar_bd.ps1` (18 tablas y 8 vistas) y trazabilidad probada con el lote 1. Se corrigió la codificación del script (tildes en Windows PowerShell) | [montar_bd.ps1](../scripts/montar_bd.ps1) | SCRUM-30 |
| 9 consultas de trazabilidad e indicadores (RF-10 a RF-13 y RN-13), probadas en pgAdmin | [07_consultas.sql](../sql/07_consultas.sql) | SCRUM-31 |
| Colección time-series `lecturas_tanque` en MongoDB con 576 lecturas **sintéticas** y agregación de la temperatura de almacenamiento por lote (RF-12) | [nosql.md](nosql.md), [nosql/](../nosql/) | SCRUM-32 |
| Bitácora de la sesión | este archivo | SCRUM-33 |
| Guía práctica de la sesión 4 aplicada a nuestro modelo: consultas del Momento 4, productores por finca N:M (Actividad 1), vehículos y recorridos de recolección (Actividad 2) y calidad fuera de rango (Actividad 3), en la copia `lacteos_taller` | [taller-sesion4.md](taller-sesion4.md), [09_taller_sesion4.sql](../sql/09_taller_sesion4.sql), [Word](../entregas/Taller_Sesion4_Lacteos_del_Valle.docx), [guía con capturas](../entregas/Guia_Sesion4_con_capturas.docx) | SCRUM-36 |
| Prototipo web (opción B: consulta + registro) conectado a PostgreSQL y MongoDB, con usuario `app_lacteos` de permisos mínimos; probado en el PC con las dos bases | [prototipo.md](prototipo.md), [prototipo/](../prototipo/), [08_rol_app.sql](../sql/08_rol_app.sql) | SCRUM-34 |

### Hallazgos

- La pregunta guía ya se responde completa para el lote 1: los clientes salen de PostgreSQL y la temperatura de MongoDB, cruzando por (Lote, Tanque, Fecha). La temperatura es de lecturas sintéticas.
- La temperatura que está en la base relacional es la de **llegada** de cada recepción, no la de almacenamiento; esta última solo existe en la NoSQL.
- En Windows PowerShell, un `.ps1` en UTF-8 sin BOM muestra mal las tildes; hay que guardarlo con BOM.
- En el MongoDB local había una base vacía `lacteso_valle`, de una guía de clase. Se borró porque no hacía parte del diseño.
- El conteo de restricciones `CHECK` es 14, no 13: se corrigió en la sesión 3.
- El prototipo responde la pregunta guía en vivo: al registrar un despacho aparece un cliente nuevo, y al registrar una lectura caliente el tanque pasa a "superó 4 °C". El trigger y los `CHECK` rechazan los datos inválidos con el nombre de la regla.
- El modelo de ejemplo de la guía difiere del nuestro: lote de una sola recepción, pruebas 1:1 con columnas fijas, `SERIAL` y temperatura ≤ 6 °C. Sus comandos tienen errores (`\c` en pgAdmin, columna `nombre_nombre`). Queda documentado para la conversación con la docente (SCRUM-24).
- A 4 de las 6 recepciones de prueba no se les midió la acidez.
- Decisión del equipo: las actividades 1 y 2 del taller quedan solo en `lacteos_taller`; el modelo oficial sigue con 18 tablas.
- Con los datos de prueba ningún lote usa leche rechazada, así que RN-09 no se puede mostrar en vivo sin agregar un lote con ese origen.

### Pendientes

- [ ] Desplegar el prototipo y las bases en la nube (épica SCRUM-7)
- [ ] Definir la ventana de almacenamiento para la temperatura del lote (SCRUM-35)
- [ ] Reemplazar las lecturas sintéticas por las del dataset (SCRUM-16)
- [ ] Confirmar la entrega del TID-A2 (SCRUM-20)
- [ ] Aclarar con la profesora qué no le cuadra de las tablas (SCRUM-24)
- [ ] Validar las reglas de negocio con las áreas (SCRUM-14)
- [ ] Confirmar la fecha de sustentación (SCRUM-17)

---

## Sesión 3 · 12-dic-2026 · Diseño físico e implementación

**Visto en clase:** paso del esquema lógico al motor, objetos de la base (tablas, vistas, índices, restricciones, secuencias, esquemas), tipos de datos, restricciones y acciones referenciales, DDL, índices B-tree y hash, organización física y particionamiento, plan de ejecución, nomenclatura, diccionario de datos y desnormalización controlada (resultado de aprendizaje RAA3).
**Asignado:** el material no menciona un trabajo independiente nuevo. Pendiente confirmarlo.

### Trabajo realizado

| Qué se hizo | Documento | Jira |
| --- | --- | --- |
| Script DDL en PostgreSQL 16: 18 tablas, 18 PK, 10 UNIQUE, 18 FK con RESTRICT, 14 CHECK, comentarios y un *trigger*; datos de prueba | [01_esquema.sql](../sql/01_esquema.sql), [04_datos_prueba.sql](../sql/04_datos_prueba.sql) | SCRUM-25 |
| 7 índices según patrones de acceso; planes de ejecución con unas 219.000 recepciones sintéticas | [02_indices.sql](../sql/02_indices.sql), [05_prueba_rendimiento.sql](../sql/05_prueba_rendimiento.sql) | SCRUM-26 |
| 6 vistas: 2 de trazabilidad y 4 de control de calidad | [03_vistas.sql](../sql/03_vistas.sql) | SCRUM-27 |
| Diccionario de datos generado desde el catálogo y documento de diseño físico | [diccionario-datos.md](diccionario-datos.md), [diseno-fisico.md](diseno-fisico.md) | SCRUM-28 |
| Criterios de calidad de la leche cruda según el Decreto 616 de 2006: límites legales en `tipo_prueba` y 2 vistas de control nuevas | [calidad.md](calidad.md#3-criterios-de-calidad-de-la-leche) | SCRUM-29 |
| Documento consolidado del TID-A2 en Markdown y Word | [tid-a2.md](tid-a2.md), [entregas/](../entregas/) | SCRUM-20 |

### Hallazgos

- Con los índices, la trazabilidad hacia atrás pasa de 20,1 ms a 0,32 ms y la hacia adelante de 1,16 ms a 0,07 ms.
- PostgreSQL no indexa las llaves foráneas por sí solo; hay que crear los índices de las consultas críticas.
- Al probar las vistas apareció un error en la regla RN-09: una recepción debe contar como aprobada solo si pasa **todas** sus pruebas, no alguna. Se corrigió en la vista y en [calidad.md](calidad.md).
- Decisión: no desnormalizar y no particionar por ahora; queda propuesto particionar `recepcion` por año si crece.
- Los criterios de calidad de la leche no son supuestos: grasa, proteína, extracto seco, densidad, acidez, mesófilos e inhibidores tienen límites legales en el Decreto 616 de 2006.

### Pendientes

- [ ] Confirmar si hay trabajo independiente para esta sesión
- [ ] Confirmar la entrega del TID-A2 (SCRUM-20)
- [ ] Aclarar con la profesora qué no le cuadra de las tablas (SCRUM-24)
- [ ] Validar las reglas de negocio con las áreas (SCRUM-14)
- [ ] Descargar los CSV del dataset (SCRUM-16)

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
- [x] Documento de entrega: [tid-a2.md](tid-a2.md) y [Word](../entregas/TID-A2_Lacteos_del_Valle.docx) (12-dic)
- [ ] Entrega (SCRUM-20)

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

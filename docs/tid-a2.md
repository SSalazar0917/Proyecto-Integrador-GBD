# TID-A2 · Modelo relacional, normalización y criterios de integridad y calidad

**Proyecto integrador:** Plataforma de gestión y trazabilidad para la cadena láctea · Lácteos del Valle S.A.S.\
**Asignatura:** Modelado y Construcción de Bases de Datos Relacionales\
**Diplomado:** Gestión de Bases de Datos\
**Elaborado por:** Sebastián Salazar y Luis Fernando Caicedo\
**Fecha:** 12 de diciembre de 2026

## 1. Introducción

Lácteos del Valle S.A.S. necesita rastrear la leche desde la finca hasta el cliente. Este trabajo transforma el modelo entidad-relación del proyecto en un esquema relacional, analiza sus dependencias y anomalías, lo normaliza hasta la forma normal de Boyce-Codd (FNBC) y establece los criterios de integridad y de calidad que debe cumplir.

El esquema responde la pregunta guía del proyecto: *¿qué clientes recibieron productos del lote X y de qué fincas y recepciones vino la leche de ese lote?* La llave común de trazabilidad es **(Lote, Tanque, Fecha)**.

## 2. Del modelo entidad-relación al modelo relacional

### 2.1 Modelo entidad-relación

Las relaciones se nombran con un verbo y se leen de la primera entidad a la segunda (por ejemplo, *productor posee finca*).

![Modelo entidad-relación de Lácteos del Valle](img/mer.png)

### 2.2 Reglas de transformación

1. Cada entidad se convierte en una tabla, con una llave primaria propia (`id_<tabla>`).
2. **Relaciones 1:N:** la llave primaria del lado 1 pasa como llave foránea a la tabla del lado N. Por ejemplo, `id_cliente` en `pedido`.
3. **Relaciones N:M:** se crea una tabla intermedia cuya llave primaria combina las llaves de ambas entidades. Son tres: `lote_origen` (lote–tanque), `lote_insumo` (lote–insumo) y `detalle_pedido` (pedido–lote).
4. Los atributos que identifican de forma única a una fila, como el documento del productor o el NIT del cliente, se declaran como llaves candidatas (`UNIQUE`).

### 2.3 Esquema relacional

Notación: la llave primaria va en **negrita** y las llaves foráneas se marcan con *(FK)*.

| Tabla | Esquema |
| -------- | ---------------------------------------- |
| productor | productor(**id_productor**, documento, nombre, telefono) |
| finca | finca(**id_finca**, id_productor *(FK)*, nombre, municipio) |
| centro_acopio | centro_acopio(**id_centro**, nombre, municipio) |
| ruta | ruta(**id_ruta**, id_centro *(FK)*, nombre) |
| tanque | tanque(**id_tanque**, id_centro *(FK)*, capacidad_litros) |
| recepcion | recepcion(**id_recepcion**, id_finca *(FK)*, id_tanque *(FK)*, id_ruta *(FK)*, fecha_hora_recepcion, litros, temp_llegada) |
| tipo_prueba | tipo_prueba(**id_tipo_prueba**, nombre, categoria, unidad, limite_minimo, limite_maximo, norma) |
| prueba_calidad | prueba_calidad(**id_prueba**, id_recepcion *(FK)*, id_tipo_prueba *(FK)*, valor, aprobada) |
| producto | producto(**id_producto**, nombre, presentacion) |
| lote_produccion | lote_produccion(**id_lote**, id_producto *(FK)*, fecha_produccion, cantidad, fecha_vencimiento) |
| lote_origen | lote_origen(**id_lote** *(FK)*, **id_tanque** *(FK)*, **fecha_recepcion**, litros_usados) |
| insumo | insumo(**id_insumo**, nombre, unidad) |
| lote_insumo | lote_insumo(**id_lote** *(FK)*, **id_insumo** *(FK)*, cantidad) |
| bodega | bodega(**id_bodega**, nombre, ubicacion) |
| inventario | inventario(**id_inventario**, id_lote *(FK)*, id_bodega *(FK)*, cantidad_disponible) |
| cliente | cliente(**id_cliente**, nit, nombre, ciudad, tipo) |
| pedido | pedido(**id_pedido**, id_cliente *(FK)*, fecha, estado) |
| detalle_pedido | detalle_pedido(**id_pedido** *(FK)*, **id_lote** *(FK)*, cantidad, precio_unitario) |

**Llaves candidatas:** productor(documento), centro_acopio(nombre), ruta(id_centro, nombre), tipo_prueba(nombre), prueba_calidad(id_recepcion, id_tipo_prueba), producto(nombre, presentacion), insumo(nombre), bodega(nombre), inventario(id_lote, id_bodega) y cliente(nit).

## 3. Dependencias funcionales y anomalías

Para mostrar el problema se parte de una planilla de recepción como la que llevaría hoy un centro de acopio con archivos sueltos. Es un ejemplo ilustrativo; el caso no trae la planilla real.

| id_recepcion | fecha_hora | documento_productor | nombre_productor | finca | municipio | tanque | centro | litros | pruebas |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 101 | 05/12/2026 06:10 | 1111111111 | Productor Uno | La Esperanza | Buga | T03 | CA-01 | 420 | grasa 3,4 %; mesófilos 50.000 UFC/ml |
| 102 | 05/12/2026 06:25 | 1111111111 | Productor Uno | El Recreo | San Pedro | T03 | CA-01 | 310 | grasa 3,6 % |

**Dependencias funcionales identificadas:**

- id_recepcion → fecha_hora, finca, tanque, litros
- finca → municipio, documento_productor
- documento_productor → nombre_productor
- tanque → centro
- tipo de prueba → unidad (la grasa siempre se mide en %)

**Anomalías que produce la planilla:**

| Anomalía | Ejemplo |
| ---------- | ---------------------------------------- |
| De actualización | Si el productor cambia de nombre, hay que corregirlo en todas sus recepciones; si se olvida una, los datos se contradicen. |
| De inserción | No se puede registrar una finca nueva hasta que entregue leche, porque la planilla solo tiene filas de recepciones. |
| De eliminación | Si se borra la única recepción de una finca, se pierden también los datos de la finca y de su productor. |
| De consulta | Las pruebas están en una sola celda de texto; no se puede buscar ni comparar un parámetro. |

## 4. Normalización

### 4.1 Primera forma normal (1FN)

**Regla:** todos los valores son atómicos y no hay grupos repetidos.
La columna *pruebas* guarda varios valores en una celda. Se separa en una tabla con una fila por prueba: prueba_calidad(**id_recepcion, tipo_prueba**, valor, unidad).

### 4.2 Segunda forma normal (2FN)

**Regla:** está en 1FN y ningún atributo depende solo de una parte de una llave compuesta.
En prueba_calidad, *unidad* depende solo de *tipo_prueba*, no de la llave completa. Esa dependencia parcial se elimina creando el catálogo tipo_prueba(**id_tipo_prueba**, nombre, categoria, unidad, limites…).

### 4.3 Tercera forma normal (3FN)

**Regla:** está en 2FN y no hay dependencias transitivas (un atributo no clave que depende de otro atributo no clave).
En la recepción hay dos cadenas: id_recepcion → finca → productor → nombre, e id_recepcion → tanque → centro. Cada cadena se separa en sus tablas: productor, finca, centro_acopio y tanque. Por la misma razón, los datos de la bodega salen del inventario a la tabla bodega.

### 4.4 Forma normal de Boyce-Codd (FNBC)

**Regla:** está en 3FN y todo determinante es una llave candidata.
Se revisaron las tablas con más de una llave candidata, que es donde suele fallar la FNBC: inventario, prueba_calidad, ruta, producto y los catálogos. En todas, los únicos determinantes son la llave primaria y las llaves candidatas declaradas. El esquema cumple FNBC.

### 4.5 Verificación tabla por tabla

| Tabla | Dependencias funcionales | 1FN | 2FN | 3FN | FNBC |
| --------- | ------------------------------- | ----- | ----- | ----- | ------ |
| productor | id_productor → documento, nombre, telefono; documento → id_productor | Sí | Sí | Sí | Sí |
| finca | id_finca → id_productor, nombre, municipio | Sí | Sí | Sí | Sí |
| centro_acopio | id_centro → nombre, municipio; nombre → id_centro | Sí | Sí | Sí | Sí |
| ruta | id_ruta → id_centro, nombre; (id_centro, nombre) → id_ruta | Sí | Sí | Sí | Sí |
| tanque | id_tanque → id_centro, capacidad_litros | Sí | Sí | Sí | Sí |
| recepcion | id_recepcion → id_finca, id_tanque, id_ruta, fecha_hora_recepcion, litros, temp_llegada | Sí | Sí | Sí | Sí |
| tipo_prueba | id_tipo_prueba → nombre, categoria, unidad, limite_minimo, limite_maximo, norma; nombre → id_tipo_prueba | Sí | Sí | Sí | Sí |
| prueba_calidad | id_prueba → id_recepcion, id_tipo_prueba, valor, aprobada | Sí | Sí | Sí | Sí |
| producto | id_producto → nombre, presentacion | Sí | Sí | Sí | Sí |
| lote_produccion | id_lote → id_producto, fecha_produccion, cantidad, fecha_vencimiento | Sí | Sí | Sí | Sí |
| lote_origen | (id_lote, id_tanque, fecha_recepcion) → litros_usados | Sí | Sí | Sí | Sí |
| insumo | id_insumo → nombre, unidad | Sí | Sí | Sí | Sí |
| lote_insumo | (id_lote, id_insumo) → cantidad | Sí | Sí | Sí | Sí |
| bodega | id_bodega → nombre, ubicacion | Sí | Sí | Sí | Sí |
| inventario | id_inventario → id_lote, id_bodega, cantidad_disponible; (id_lote, id_bodega) → id_inventario | Sí | Sí | Sí | Sí |
| cliente | id_cliente → nit, nombre, ciudad, tipo; nit → id_cliente | Sí | Sí | Sí | Sí |
| pedido | id_pedido → id_cliente, fecha, estado | Sí | Sí | Sí | Sí |
| detalle_pedido | (id_pedido, id_lote) → cantidad, precio_unitario | Sí | Sí | Sí | Sí |

## 5. Criterios de integridad

| Tipo | Criterio |
| -------- | ------------------------------------------ |
| De entidad | Toda tabla tiene una llave primaria única y no nula. Las tres tablas intermedias usan llave compuesta. |
| Referencial | Toda llave foránea apunta a una fila existente. Al borrar se aplica **RESTRICT**: no se puede borrar un registro que otro usa (por ejemplo, un lote ya despachado). Nada se borra en cascada, porque la trazabilidad necesita el historial completo. |
| De dominio | Litros, cantidades y precios mayores que 0; inventario no negativo; temperatura de llegada entre -5 y 40 °C; vencimiento posterior a la producción; categoría, estado del pedido y tipo de cliente dentro de listas cerradas; el límite mínimo de una prueba no puede superar al máximo. |
| De negocio | La ruta y el tanque de una recepción pertenecen al mismo centro de acopio; un lote no usa más leche de la recibida en ese tanque ese día; un lote no se despacha si alguna recepción de su leche no tiene pruebas o tiene una prueba rechazada; no se despacha un lote vencido. |

Las reglas de entidad, referenciales y de dominio las hace cumplir el motor con restricciones (`PRIMARY KEY`, `FOREIGN KEY`, `UNIQUE`, `NOT NULL`, `CHECK`). Las de negocio cruzan varias tablas: se controlan con un *trigger* y con consultas de control.

## 6. Criterios de calidad

### 6.1 Calidad de los datos (dimensiones DAMA)

| Dimensión | Criterio en el proyecto | Meta |
| -------- | ------------------------------ | ------------- |
| Exactitud | La temperatura de llegada coincide con el sensor del tanque (±1 °C, supuesto); ninguna prueba aprobada está fuera de los límites legales | 95 % de las recepciones; 0 pruebas fuera de límite |
| Completitud | Toda recepción tiene finca, tanque, ruta, fecha, litros y al menos una prueba; todo lote tiene origen | 100 % |
| Consistencia | Litros usados ≤ litros recibidos; producido ≥ inventario + despachado | 0 casos fuera de regla |
| Actualidad | Las recepciones se registran el mismo día | 100 % |
| Validez | Los valores cumplen las reglas de dominio | 100 % |
| Unicidad | Documento, NIT, nombres de catálogo y (lote, bodega) no se repiten | 0 duplicados |

Cada área responde por la calidad de los datos que registra: acopio por productores, fincas y recepciones; laboratorio por las pruebas; planta por los lotes; bodega por el inventario; y comercial por clientes y pedidos.

### 6.2 Calidad de la leche cruda

Los límites de aceptación de la leche no son supuestos: salen de la norma colombiana y se guardan en la tabla tipo_prueba. Una recepción se acepta solo si pasa **todas** sus pruebas con límite.

| Prueba | Unidad | Límite | Norma |
| ------------- | -------- | ---------- | ---------- |
| Grasa | % m/v | mínimo 3,00 | Decreto 616 de 2006 |
| Proteína | % m/v | mínimo 2,90 | Decreto 1880 de 2011 |
| Extracto seco total | % m/m | mínimo 11,30 | Decreto 616 de 2006 |
| Densidad a 15 °C | g/ml | entre 1,030 y 1,033 | Decreto 616 de 2006 |
| Acidez | % ácido láctico | entre 0,13 y 0,17 | Decreto 616 de 2006 |
| Recuento de mesófilos aerobios | UFC/ml | menos de 700.000 | Decreto 616 de 2006 |
| Inhibidores (antibióticos) | presencia | ausencia | Decreto 616 de 2006 |
| Células somáticas y urea | — | sin límite legal; se registran como información | — |

Además, la leche cruda debe enfriarse lo antes posible a 4 °C; una recepción por encima de esa temperatura genera una alerta.

## 7. Justificación técnica

| Decisión | Justificación |
| ------------------ | ------------------------------ |
| Tabla intermedia lote_origen con llave (lote, tanque, fecha) | Resuelve la relación N:M entre lotes y tanques y es exactamente la llave de trazabilidad del proyecto. |
| detalle_pedido apunta al lote, no solo al producto | Sin esto no se podría saber qué clientes recibieron un lote. |
| Catálogos tipo_prueba, bodega, ruta e insumo | Eliminan dependencias parciales y transitivas (2FN y 3FN) y evitan repetir datos. |
| Límites legales en tipo_prueba | Cada prueba se evalúa contra la norma vigente sin escribir los límites en el código. |
| Se guarda aprobada en cada prueba | Los límites pueden cambiar con el tiempo; guardar la decisión del laboratorio conserva el historial de lo aceptado. |
| Se guarda precio_unitario en el detalle | Conserva el precio del momento de la venta, que luego puede cambiar. |
| Se guarda fecha_vencimiento en el lote | La vida útil puede variar entre lotes (supuesto por validar con producción). |
| El productor no se guarda en la recepción | Se obtiene a través de la finca; guardarlo dos veces sería una dependencia transitiva. |
| Borrado RESTRICT en todas las relaciones | Protege el historial que necesita la trazabilidad. |

## 8. Conclusión

El esquema relacional de Lácteos del Valle tiene 18 tablas, cumple la forma normal de Boyce-Codd y permite reconstruir el recorrido de un lote hacia el cliente y hacia la finca de origen. Los criterios de integridad los hace cumplir el propio motor de base de datos, y los criterios de calidad combinan las dimensiones de DAMA para los datos con los límites del Decreto 616 de 2006 para la leche. Queda pendiente validar las reglas de negocio con las áreas de la empresa.

## Referencias

- Coronel, C., y Morris, S. (2019). *Database systems: Design, implementation, & management* (13.ª ed.). Cengage Learning.
- DAMA International. (2017). *DAMA-DMBOK: Data management body of knowledge* (2.ª ed.). Technics Publications.
- Date, C. J. (2019). *Database design and relational theory: Normal forms and all that jazz* (2.ª ed.). Apress.
- Elmasri, R., y Navathe, S. B. (2016). *Fundamentals of database systems* (7.ª ed.). Pearson.
- Ministerio de la Protección Social. (2006). *Decreto 616 de 2006: reglamento técnico sobre los requisitos que debe cumplir la leche para el consumo humano*.
- Ministerio de Salud y Protección Social. (s. f.). *Perfil sanitario nacional de leche cruda*. https://www.minsalud.gov.co/sites/rid/Lists/BibliotecaDigital/RIDE/VS/PP/SNA/Perfil-sanitario-nacional-leche-cruda.pdf

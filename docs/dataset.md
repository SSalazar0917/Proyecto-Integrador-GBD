# Dataset de tanques de leche

**Revisado:** 5-dic-2026, a partir de la página pública del dataset. Las columnas exactas de los CSV quedan pendientes: hay que descargarlos desde Mendeley Data.

**Equipo:** Sebastián Salazar y Luis Fernando Caicedo

## Ficha

| Campo | Valor |
| --- | --- |
| Nombre oficial | *Dataset on Bulk Milk Tank Performance* (en el curso aparece como *Dairy Tank Monitoring Data*) |
| Versión | 3, publicada el 18 de marzo de 2026 |
| DOI | [10.17632/2sw758pw38.3](https://data.mendeley.com/datasets/2sw758pw38) |
| Licencia | CC BY 4.0 (se puede usar citando la fuente) |
| Origen | Tres fincas lecheras de Toledo, España, con análisis de laboratorio de LILCAM (Laboratorio Interprofesional Lácteo de Castilla-La Mancha) |
| Periodos | Finca 1: 3-ago al 15-oct de 2024 · Finca 2: 27-nov-2025 al 27-ene-2026 · Finca 3: 15-ene al 15-mar de 2026 |
| Formato | Archivos CSV separados por tipo de medición y por finca |

## Qué contiene

| Categoría | Contenido | Frecuencia | Destino en el proyecto |
| --- | --- | --- | --- |
| Monitoreo del tanque | Temperatura y agitación medidas por sensores IoT dentro del tanque | Continua (intervalo exacto por confirmar en los CSV) | NoSQL, colección `lecturas` |
| Datos ambientales | Temperatura y humedad de la estación meteorológica de AEMET más cercana | **Diaria** | NoSQL o relacional, una fila por día y ubicación |
| Calidad | Grasa, recuento bacteriano (UFC/ml), células somáticas, urea y otros indicadores | Por análisis de laboratorio | Relacional, `tipo_prueba` y `prueba_calidad` |

## Hallazgos que cambian el diseño

1. **La temperatura y la humedad ambiente no vienen de sensores del tanque.** Son datos diarios de una estación meteorológica. No deben modelarse como lecturas por minuto de cada tanque, sino como un registro diario por ubicación.
2. **Los resultados de laboratorio sí sirven para la base relacional.** Sus parámetros (grasa, UFC/ml, células somáticas, urea) son exactamente los registros de `tipo_prueba` y `prueba_calidad`.
3. **En el dataset, los tanques están en las fincas.** En el caso de Lácteos del Valle, los tanques están en los centros de acopio. Al cargar los datos, cada finca del dataset se tomará como un tanque de un centro de acopio. Esta adaptación debe quedar documentada.

## Pendiente

- [ ] Descargar los CSV y anotar las columnas, unidades y el intervalo de las lecturas

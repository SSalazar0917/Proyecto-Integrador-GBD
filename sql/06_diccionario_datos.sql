-- =====================================================================
-- Proyecto integrador · Lácteos del Valle S.A.S.
-- Equipo: Sebastián Salazar y Luis Fernando Caicedo
-- 06_diccionario_datos.sql · Diccionario de datos desde el catálogo
-- Motor: PostgreSQL 16
-- =====================================================================
-- Lista cada columna con su tipo, nulabilidad, valor por defecto,
-- restricciones y descripción (COMMENT ON). Es la fuente de
-- docs/diccionario-datos.md: si cambia el esquema, se vuelve a generar.
-- =====================================================================

SELECT c.relname                                     AS tabla,
       obj_description(c.oid, 'pg_class')            AS descripcion_tabla,
       a.attnum                                      AS orden,
       a.attname                                     AS columna,
       format_type(a.atttypid, a.atttypmod)          AS tipo,
       CASE WHEN a.attnotnull THEN 'No' ELSE 'Sí' END AS admite_nulo,
       CASE WHEN a.attidentity = 'a' THEN 'identidad (generado)'
            ELSE pg_get_expr(d.adbin, d.adrelid) END AS por_defecto,
       (SELECT string_agg(
                 CASE con.contype
                   WHEN 'p' THEN 'PK'
                   WHEN 'u' THEN 'UQ'
                   WHEN 'f' THEN 'FK → ' || con.confrelid::regclass::text
                   WHEN 'c' THEN 'CK'
                 END, ', ' ORDER BY con.contype DESC)
        FROM pg_constraint con
        WHERE con.conrelid = c.oid AND a.attnum = ANY (con.conkey))
                                                     AS restricciones,
       col_description(c.oid, a.attnum)              AS descripcion
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace AND n.nspname = 'lacteos'
JOIN pg_attribute a ON a.attrelid = c.oid AND a.attnum > 0 AND NOT a.attisdropped
LEFT JOIN pg_attrdef d ON d.adrelid = c.oid AND d.adnum = a.attnum
WHERE c.relkind = 'r'
ORDER BY c.oid, a.attnum;

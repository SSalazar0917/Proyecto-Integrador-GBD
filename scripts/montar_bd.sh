#!/usr/bin/env bash
# =====================================================================
# Proyecto integrador · Lácteos del Valle S.A.S.
# Equipo: Sebastián Salazar y Luis Fernando Caicedo
# montar_bd.sh · Crea la base "lacteos" en PostgreSQL (Linux o macOS)
# =====================================================================
# Uso, desde la carpeta del repositorio:
#   bash scripts/montar_bd.sh            # con datos de prueba
#   bash scripts/montar_bd.sh --sin-datos
# Usa las variables PGUSER, PGHOST y PGPASSWORD si están definidas.
# =====================================================================
set -euo pipefail
BASE="${BASE:-lacteos}"
RAIZ="$(cd "$(dirname "$0")/.." && pwd)"
export PGCLIENTENCODING=UTF8

psql -d postgres -v ON_ERROR_STOP=1 -c "DROP DATABASE IF EXISTS $BASE;" -c "CREATE DATABASE $BASE ENCODING 'UTF8';"
SCRIPTS=(01_esquema.sql 02_indices.sql 03_vistas.sql)
[[ "${1:-}" == "--sin-datos" ]] || SCRIPTS+=(04_datos_prueba.sql)
for s in "${SCRIPTS[@]}"; do
  echo "Ejecutando $s..."
  psql -d "$BASE" -v ON_ERROR_STOP=1 -q -f "$RAIZ/sql/$s"
done
echo
echo "Comprobación (debe mostrar 18 tablas y 8 vistas):"
psql -d "$BASE" -c "SELECT 'tablas' AS objeto, count(*) FROM information_schema.tables WHERE table_schema='lacteos' AND table_type='BASE TABLE' UNION ALL SELECT 'vistas', count(*) FROM information_schema.views WHERE table_schema='lacteos';"
echo "Base $BASE lista."

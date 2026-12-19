# =====================================================================
# Proyecto integrador · Lácteos del Valle S.A.S.
# Equipo: Sebastián Salazar y Luis Fernando Caicedo
# montar_bd.ps1 · Crea la base "lacteos" en PostgreSQL (Windows)
# =====================================================================
# Uso, desde la carpeta del repositorio, en PowerShell:
#   .\scripts\montar_bd.ps1
# Pide la contraseña del usuario postgres que se definió al instalar.
# Para no cargar los datos de prueba: .\scripts\montar_bd.ps1 -SinDatos
# =====================================================================
param(
    [string]$Usuario = "postgres",
    [string]$Base = "lacteos",
    [switch]$SinDatos
)
$ErrorActionPreference = "Stop"

# Consola en UTF-8 para que tildes y eñes de psql se vean bien
$codificacionAnterior = [Console]::OutputEncoding
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

# Busca psql en el PATH o en la carpeta de instalación por defecto
$psql = (Get-Command psql -ErrorAction SilentlyContinue).Source
if (-not $psql) {
    $psql = Get-ChildItem "C:\Program Files\PostgreSQL\*\bin\psql.exe" -ErrorAction SilentlyContinue |
            Sort-Object FullName -Descending | Select-Object -First 1 -ExpandProperty FullName
}
if (-not $psql) { throw "No se encontró psql. Instala PostgreSQL desde https://www.postgresql.org/download/windows/" }
Write-Host "Usando $psql"

$seguro = Read-Host "Contraseña del usuario $Usuario" -AsSecureString
$env:PGPASSWORD = [Runtime.InteropServices.Marshal]::PtrToStringAuto(
    [Runtime.InteropServices.Marshal]::SecureStringToBSTR($seguro))
$env:PGCLIENTENCODING = "UTF8"

$raiz = Split-Path -Parent $PSScriptRoot
& $psql -U $Usuario -d postgres -v ON_ERROR_STOP=1 -c "DROP DATABASE IF EXISTS $Base;" -c "CREATE DATABASE $Base ENCODING 'UTF8';"
if ($LASTEXITCODE -ne 0) { throw "No se pudo crear la base $Base" }

$scripts = @("01_esquema.sql", "02_indices.sql", "03_vistas.sql")
if (-not $SinDatos) { $scripts += "04_datos_prueba.sql" }
foreach ($s in $scripts) {
    Write-Host "Ejecutando $s..."
    & $psql -U $Usuario -d $Base -v ON_ERROR_STOP=1 -q -f (Join-Path $raiz "sql\$s")
    if ($LASTEXITCODE -ne 0) { throw "Falló $s" }
}

Write-Host "`nComprobación (debe mostrar 18 tablas y 8 vistas):"
& $psql -U $Usuario -d $Base -c "SELECT 'tablas' AS objeto, count(*) FROM information_schema.tables WHERE table_schema='lacteos' AND table_type='BASE TABLE' UNION ALL SELECT 'vistas', count(*) FROM information_schema.views WHERE table_schema='lacteos';"
Remove-Item Env:PGPASSWORD
[Console]::OutputEncoding = $codificacionAnterior
Write-Host "Base $Base lista."

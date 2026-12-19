# =====================================================================
# Proyecto integrador · Lácteos del Valle S.A.S.
# Equipo: Sebastián Salazar y Luis Fernando Caicedo
# configurar.ps1 · Prepara el prototipo en Windows (se corre una vez)
# =====================================================================
# Uso, desde la carpeta del repositorio:
#   powershell -ExecutionPolicy Bypass -File .\prototipo\configurar.ps1
# Hace tres cosas:
#   1. Crea el entorno virtual de Python (.venv) e instala las librerías.
#   2. Crea el usuario app_lacteos en PostgreSQL con permisos mínimos
#      (sql/08_rol_app.sql). Pide la clave de postgres y la nueva clave
#      de app_lacteos sin mostrarlas.
#   3. Guarda la configuración en prototipo\.env (no se sube a GitHub).
# Si vuelves a montar la base con montar_bd.ps1, corre este script otra
# vez: montar la base borra los permisos de app_lacteos.
# =====================================================================
$ErrorActionPreference = "Stop"
$codificacionAnterior = [Console]::OutputEncoding
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$carpeta = $PSScriptRoot
$raiz = Split-Path -Parent $carpeta

# --- 1. Python y librerías -------------------------------------------
$python = (Get-Command py -ErrorAction SilentlyContinue).Source
$argsPython = @("-3")
if (-not $python) {
    $python = (Get-Command python -ErrorAction SilentlyContinue).Source
    $argsPython = @()
}
if (-not $python) { throw "No se encontró Python. Instálalo desde https://www.python.org/downloads/ (marca 'Add python.exe to PATH')." }
& $python @argsPython --version

$venvPython = Join-Path $carpeta ".venv\Scripts\python.exe"
if (-not (Test-Path $venvPython)) {
    Write-Host "Creando el entorno virtual..."
    & $python @argsPython -m venv (Join-Path $carpeta ".venv")
    if ($LASTEXITCODE -ne 0) { throw "No se pudo crear el entorno virtual" }
}
Write-Host "Instalando librerías (flask, psycopg, pymongo)..."
& $venvPython -m pip install --quiet --upgrade pip
& $venvPython -m pip install --quiet -r (Join-Path $carpeta "requirements.txt")
if ($LASTEXITCODE -ne 0) { throw "No se pudieron instalar las librerías" }

# --- 2. Usuario de PostgreSQL con permisos mínimos -------------------
$psql = (Get-Command psql -ErrorAction SilentlyContinue).Source
if (-not $psql) {
    $psql = Get-ChildItem "C:\Program Files\PostgreSQL\*\bin\psql.exe" -ErrorAction SilentlyContinue |
            Sort-Object FullName -Descending | Select-Object -First 1 -ExpandProperty FullName
}
if (-not $psql) { throw "No se encontró psql (PostgreSQL)." }

function Leer-Clave($texto) {
    $seguro = Read-Host $texto -AsSecureString
    return [Runtime.InteropServices.Marshal]::PtrToStringAuto(
        [Runtime.InteropServices.Marshal]::SecureStringToBSTR($seguro))
}

$env:PGPASSWORD = Leer-Clave "Contraseña del usuario postgres"
$claveApp = Leer-Clave "Nueva contraseña para app_lacteos (la usa el prototipo)"
if ([string]::IsNullOrWhiteSpace($claveApp)) { throw "La contraseña de app_lacteos no puede quedar vacía." }
$env:PGCLIENTENCODING = "UTF8"

& $psql -U postgres -d lacteos -v ON_ERROR_STOP=1 -q -v "clave=$claveApp" -f (Join-Path $raiz "sql\08_rol_app.sql")
$resultado = $LASTEXITCODE
Remove-Item Env:PGPASSWORD
if ($resultado -ne 0) { throw "No se pudo crear el usuario app_lacteos. ¿Está montada la base lacteos?" }

# --- 3. Archivo .env --------------------------------------------------
$env_texto = @"
PG_HOST=localhost
PG_PORT=5432
PG_DB=lacteos
PG_USER=app_lacteos
PG_PASSWORD=$claveApp
MONGO_URI=mongodb://localhost:27017
MONGO_DB=lacteos
PUERTO=5000
"@
[System.IO.File]::WriteAllText((Join-Path $carpeta ".env"), $env_texto, (New-Object System.Text.UTF8Encoding $false))

[Console]::OutputEncoding = $codificacionAnterior
Write-Host "`nListo. Para abrir el prototipo: powershell -ExecutionPolicy Bypass -File .\prototipo\iniciar.ps1"

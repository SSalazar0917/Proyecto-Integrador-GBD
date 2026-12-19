# =====================================================================
# Proyecto integrador · Lácteos del Valle S.A.S.
# Equipo: Sebastián Salazar y Luis Fernando Caicedo
# iniciar.ps1 · Abre el prototipo en http://127.0.0.1:5000
# =====================================================================
# Uso, desde la carpeta del repositorio:
#   powershell -ExecutionPolicy Bypass -File .\prototipo\iniciar.ps1
# Para detenerlo: Ctrl + C en esta ventana.
# =====================================================================
$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$carpeta = $PSScriptRoot
$venvPython = Join-Path $carpeta ".venv\Scripts\python.exe"
if (-not (Test-Path $venvPython) -or -not (Test-Path (Join-Path $carpeta ".env"))) {
    throw "Primero corre prototipo\configurar.ps1"
}

$env:PYTHONUTF8 = "1"
# Abre el navegador dos segundos después, cuando el servidor ya está arriba
Start-Process powershell -WindowStyle Hidden -ArgumentList '-NoProfile', '-Command', 'Start-Sleep 2; Start-Process http://127.0.0.1:5000'
Write-Host "Prototipo en http://127.0.0.1:5000  (Ctrl + C para detenerlo)"
& $venvPython (Join-Path $carpeta "app.py")

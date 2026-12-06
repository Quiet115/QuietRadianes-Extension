# Instalador de Descarga RADIAN DIAN. No necesita permisos de administrador.
# Copia la extensión a una carpeta fija, la registra en Configuración > Aplicaciones
# y abre la página de extensiones del navegador. Chrome exige que los últimos pasos
# (activar el modo de desarrollador y elegir la carpeta) los haga la persona.
param(
  [string]$Destino = (Join-Path $env:LOCALAPPDATA 'DescargaRadian'),
  [switch]$SinNavegador,
  [switch]$SinPausa
)
$ErrorActionPreference = 'Stop'
$Clave = 'DescargaRadianDIAN'
$Origen = Join-Path $PSScriptRoot 'extension-chrome'
$Carpeta = Join-Path $Destino 'extension'

function Get-NavegadorInstalado {
  $opciones = @(
    @{ Nombre = 'Chrome'; Exe = 'chrome.exe'; Url = 'chrome://extensions' },
    @{ Nombre = 'Brave'; Exe = 'brave.exe'; Url = 'brave://extensions' },
    @{ Nombre = 'Edge'; Exe = 'msedge.exe'; Url = 'edge://extensions' }
  )
  foreach ($o in $opciones) {
    foreach ($raiz in 'HKCU', 'HKLM') {
      try {
        $ruta = (Get-Item "${raiz}:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\$($o.Exe)" -ErrorAction Stop).GetValue('')
        if ($ruta -and (Test-Path $ruta)) { return @{ Nombre = $o.Nombre; Ruta = $ruta; Url = $o.Url } }
      } catch { }
    }
  }
  return $null
}

try {
  Write-Host ''
  Write-Host '== Descarga RADIAN DIAN: instalación ==' -ForegroundColor Green

  if (-not (Test-Path (Join-Path $Origen 'manifest.json'))) {
    throw "No encuentro la carpeta 'extension-chrome' junto a este instalador. Descomprime el ZIP completo y ejecuta Instalar.bat desde ahí."
  }
  $version = (Get-Content (Join-Path $Origen 'manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json).version

  # 1. Copiar archivos (si ya había una instalación, se reemplaza)
  if (Test-Path $Carpeta) { Remove-Item $Carpeta -Recurse -Force }
  New-Item -ItemType Directory -Path $Carpeta -Force | Out-Null
  Copy-Item (Join-Path $Origen '*') $Carpeta -Recurse -Force
  foreach ($f in 'Desinstalar.ps1', 'Desinstalar.bat', 'Actualizar.ps1', 'Actualizar.bat') {
    Copy-Item (Join-Path $PSScriptRoot $f) $Destino -Force
  }
  Write-Host "Extensión $version copiada a: $Carpeta"

  # 2. Registrar en Configuración > Aplicaciones (solo para este usuario)
  $reg = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\$Clave"
  New-Item -Path $reg -Force | Out-Null
  Set-ItemProperty $reg DisplayName 'Descarga RADIAN DIAN (extensión)'
  Set-ItemProperty $reg DisplayVersion $version
  Set-ItemProperty $reg InstallLocation $Destino
  Set-ItemProperty $reg UninstallString "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$(Join-Path $Destino 'Desinstalar.ps1')`""
  Set-ItemProperty $reg NoModify 1 -Type DWord
  Set-ItemProperty $reg NoRepair 1 -Type DWord

  # 3. Ruta al portapapeles y página de extensiones
  Set-Clipboard -Value $Carpeta
  $nav = $null
  if (-not $SinNavegador) { $nav = Get-NavegadorInstalado }
  if ($nav) { Start-Process $nav.Ruta $nav.Url }

  $esNav = if ($nav) { $nav.Nombre } else { 'tu navegador' }
  Write-Host ''
  Write-Host "Faltan 3 pasos en $esNav (Chrome no deja hacerlos desde fuera):" -ForegroundColor Yellow
  Write-Host '  1. Activa "Modo de desarrollador" (arriba a la derecha).'
  Write-Host '  2. Pulsa "Cargar descomprimida" (o "Cargar extensión sin empaquetar").'
  Write-Host '  3. En la ventana, pega la ruta con Ctrl+V en el campo de la carpeta y pulsa "Seleccionar carpeta".'
  Write-Host ''
  Write-Host "La ruta ya está en el portapapeles: $Carpeta"
  if (-not $nav -and -not $SinNavegador) { Write-Host 'No encontré Chrome, Brave ni Edge: abre a mano la página de extensiones de tu navegador.' }
  Write-Host ''
  Write-Host 'Para quitarla: Configuración > Aplicaciones > "Descarga RADIAN DIAN", o ejecuta Desinstalar.bat.'
  Write-Host 'Para actualizar: ejecuta Actualizar.bat (en la misma carpeta de instalación).'
} catch {
  Write-Host ''
  Write-Host "No se pudo instalar: $($_.Exception.Message)" -ForegroundColor Red
  $fallo = $true
}
if (-not $SinPausa) { Write-Host ''; Read-Host 'Pulsa Entrar para cerrar' | Out-Null }
if ($fallo) { exit 1 }

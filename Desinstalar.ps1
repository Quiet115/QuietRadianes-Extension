# Desinstalador de Descarga RADIAN DIAN: borra la carpeta de la extensión y su entrada en
# Configuración > Aplicaciones. La tarjeta dentro del navegador solo la puede quitar la persona.
param(
  [string]$Destino = (Join-Path $env:LOCALAPPDATA 'DescargaRadian'),
  [switch]$SinNavegador,
  [switch]$SinPausa,
  [switch]$Si
)
$ErrorActionPreference = 'Stop'
$Clave = 'DescargaRadianDIAN'
$reg = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\$Clave"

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
  Write-Host '== Descarga RADIAN DIAN: desinstalación ==' -ForegroundColor Green
  # Seguro: solo borra una carpeta que contenga la extensión.
  $hayCarpeta = Test-Path (Join-Path $Destino 'extension\manifest.json')
  if (-not $hayCarpeta -and -not (Test-Path $reg)) {
    Write-Host 'No hay nada instalado con este instalador.'
  } else {
    $cancelado = $false
    if (-not $Si) {
      $r = Read-Host "Se borrará $Destino y su entrada en Aplicaciones. Tus descargas no se tocan. ¿Continuar? (S/N)"
      if ($r -notmatch '^[sSyY]') { Write-Host 'Cancelado, no se borró nada.'; $cancelado = $true }
    }
    if (-not $cancelado) {
      if (Test-Path $reg) { Remove-Item $reg -Recurse -Force }
      if ($hayCarpeta) {
        # Este script puede estar dentro de la carpeta: se borra en segundo plano cuando termine.
        $orden = "timeout /t 3 /nobreak >nul & rmdir /s /q `"$Destino`""
        Start-Process cmd.exe -ArgumentList '/c', $orden -WindowStyle Hidden
      }
      Write-Host 'Carpeta y entrada de Aplicaciones eliminadas.'

      $nav = $null
      if (-not $SinNavegador) { $nav = Get-NavegadorInstalado }
      if ($nav) { Start-Process $nav.Ruta $nav.Url }
      Write-Host ''
      Write-Host 'Último paso, en el navegador:' -ForegroundColor Yellow
      Write-Host '  Busca la tarjeta "Descarga RADIAN DIAN" y pulsa "Quitar" (Chrome no deja hacerlo desde fuera).'
      Write-Host '  Si dice que no se pudo cargar la extensión, también basta con pulsar "Quitar".'
      Write-Host 'La lista de CUFE guardada se va con la extensión.'
    }
  }
} catch {
  Write-Host ''
  Write-Host "No se pudo desinstalar: $($_.Exception.Message)" -ForegroundColor Red
  $fallo = $true
}
if (-not $SinPausa) { Write-Host ''; Read-Host 'Pulsa Entrar para cerrar' | Out-Null }
if ($fallo) { exit 1 }

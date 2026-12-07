# Instalador de Descarga RADIAN DIAN. No necesita permisos de administrador.
# Copia la extensión a una carpeta fija, la registra en Configuración > Aplicaciones
# abre la página de extensiones del navegador y, al final, la DIAN. Chrome exige que los pasos
# que autorizan la extensión (modo de desarrollador y cargarla) los haga la persona.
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

# Chrome ignora las direcciones chrome:// que le pasa otro programa, así que se abre una ventana
# en blanco y se pega la dirección en su barra. Solo escribe si la ventana de delante es esa
# ventana en blanco: nunca sobre una página que ya tuvieras abierta.
function Open-PaginaExtensiones($nav, [string[]]$Extra = @()) {
  try {
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -Namespace Radian -Name Ventana -MemberDefinition @'
[DllImport("user32.dll")] public static extern System.IntPtr GetForegroundWindow();
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(System.IntPtr h, System.Text.StringBuilder s, int max);
'@
    $enBlanco = {
      $titulo = New-Object System.Text.StringBuilder 256
      [void][Radian.Ventana]::GetWindowText([Radian.Ventana]::GetForegroundWindow(), $titulo, 256)
      $titulo.ToString().StartsWith('about:blank')
    }
    Start-Process $nav.Ruta -ArgumentList ($Extra + @('--new-window', 'about:blank'))
    $fin = (Get-Date).AddSeconds(15)
    while (-not (& $enBlanco)) {
      if ((Get-Date) -gt $fin) { return $false }
      Start-Sleep -Milliseconds 250
    }
    Start-Sleep -Milliseconds 900
    Set-Clipboard -Value $nav.Url
    foreach ($teclas in '^l', '^v', '{ENTER}') {
      if ($teclas -ne '{ENTER}' -and -not (& $enBlanco)) { return $false }
      [System.Windows.Forms.SendKeys]::SendWait($teclas)
      Start-Sleep -Milliseconds 300
    }
    Start-Sleep -Milliseconds 700
    return $true
  } catch {
    return $false
  }
}

try {
  Write-Host ''
  Write-Host '== Descarga RADIAN DIAN: instalación ==' -ForegroundColor Green

  if (-not (Test-Path (Join-Path $Origen 'manifest.json'))) {
    throw "No encuentro la carpeta 'extension-chrome' junto a este instalador. Descomprime el ZIP completo y ejecuta Instalar.bat desde ahí."
  }
  $version = (Get-Content (Join-Path $Origen 'manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json).version

  # 1. Copiar archivos (si ya había una instalación, se reemplaza)
  $yaEstaba = Test-Path (Join-Path $Carpeta 'manifest.json')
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

  # 3. Abrir la página de extensiones y dejar la ruta en el portapapeles
  $nav = $null
  if (-not $SinNavegador) { $nav = Get-NavegadorInstalado }
  $abierta = $false
  if ($nav) {
    Write-Host ''
    Write-Host "Abriendo la página de extensiones en $($nav.Nombre). No toques el teclado unos segundos..."
    $abierta = Open-PaginaExtensiones $nav
  }
  Set-Clipboard -Value $Carpeta

  Write-Host ''
  if ($nav -and -not $abierta) {
    Write-Host "No pude abrir la página sola: escribe $($nav.Url) en la barra de direcciones." -ForegroundColor Yellow
  } elseif (-not $nav -and -not $SinNavegador) {
    Write-Host 'No encontré Chrome, Brave ni Edge: abre a mano la página de extensiones de tu navegador.' -ForegroundColor Yellow
  }
  if ($yaEstaba) {
    Write-Host 'Ya estaba instalada: en la tarjeta "Descarga RADIAN DIAN" pulsa la flecha circular (recargar).' -ForegroundColor Yellow
    Write-Host 'Si no ves la tarjeta, sigue los 3 pasos de abajo.'
  }
  Write-Host 'Tu parte (Chrome no deja que un programa la haga):' -ForegroundColor Yellow
  Write-Host '  1. Activa "Modo de desarrollador" (arriba a la derecha).'
  Write-Host '  2. Pulsa "Cargar descomprimida" (o "Cargar extensión sin empaquetar").'
  Write-Host '  3. En la ventana, pulsa Ctrl+V en el campo de la carpeta y "Seleccionar carpeta".'
  Write-Host ''
  Write-Host "La ruta ya está en el portapapeles: $Carpeta"
  Write-Host ''
  Write-Host 'Para quitarla: Configuración > Aplicaciones > "Descarga RADIAN DIAN", o ejecuta Desinstalar.bat.'
  Write-Host 'Para actualizar: ejecuta Actualizar.bat (en la misma carpeta de instalación).'

  # 4. Cuando la persona termine, abrir la DIAN
  if ($nav -and -not $SinPausa) {
    Write-Host ''
    Read-Host 'Cuando la extensión aparezca en la lista, pulsa Entrar y abro la DIAN' | Out-Null
    Start-Process $nav.Ruta 'https://catalogo-vpfe.dian.gov.co/Document/Received'
    $SinPausa = $true
  }
} catch {
  Write-Host ''
  Write-Host "No se pudo instalar: $($_.Exception.Message)" -ForegroundColor Red
  $fallo = $true
}
if (-not $SinPausa) { Write-Host ''; Read-Host 'Pulsa Entrar para cerrar' | Out-Null }
if ($fallo) { exit 1 }

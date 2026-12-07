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
      $abierta = $false
      if ($nav) {
        Write-Host "Abriendo la página de extensiones en $($nav.Nombre). No toques el teclado unos segundos..."
        $abierta = Open-PaginaExtensiones $nav
      }
      Write-Host ''
      if (-not $abierta -and -not $SinNavegador) { Write-Host 'Si no se abrió, escribe chrome://extensions en la barra de direcciones.' }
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

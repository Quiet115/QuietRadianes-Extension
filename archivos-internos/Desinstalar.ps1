# Desinstalador de QuietRadianes-Extensión: borra la carpeta de la extensión y su entrada en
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

# Los navegadores ignoran las direcciones chrome:// que les pasa otro programa, así que se abre una ventana
# en blanco y se pega la dirección en su barra. Solo escribe si la ventana de delante es esa
# ventana en blanco: nunca sobre una página que ya tuvieras abierta.
function Open-PaginaExtensiones($nav, [string[]]$Extra = @()) {
  try {
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -Namespace Radian -Name Ventana -MemberDefinition @'
[DllImport("user32.dll")] public static extern System.IntPtr GetForegroundWindow();
[DllImport("user32.dll")] public static extern bool ShowWindow(System.IntPtr h, int cmd);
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
    # Maximizada, para que no esconda botones (Edge oculta el interruptor en ventanas estrechas)
    [void][Radian.Ventana]::ShowWindow([Radian.Ventana]::GetForegroundWindow(), 3)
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
  Write-Host '== QuietRadianes-Extensión: desinstalación ==' -ForegroundColor Green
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
      # Navegador elegido al instalar (se lee antes de borrar la entrada)
      $guardado = Get-ItemProperty $reg -ErrorAction SilentlyContinue
      if (Test-Path $reg) { Remove-Item $reg -Recurse -Force }
      # La tarea de actualización automática, solo si es de esta instalación
      $tarea = Get-ScheduledTask -TaskName 'QuietRadianes-Extension actualizar' -ErrorAction SilentlyContinue
      if ($tarea -and $tarea.Actions[0].Execute -eq (Join-Path $Destino 'QuietRadianes-Extension.exe')) { $tarea | Unregister-ScheduledTask -Confirm:$false }
      # Iconos de la aplicación, solo si apuntan a esta instalación
      $shell = New-Object -ComObject WScript.Shell
      foreach ($donde in [Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('Programs')) {
        $acceso = Join-Path $donde 'QuietRadianes-Extensión.lnk'
        if ((Test-Path $acceso) -and $shell.CreateShortcut($acceso).TargetPath -eq (Join-Path $Destino 'QuietRadianes-Extension.exe')) { Remove-Item $acceso -Force }
      }
      if ($hayCarpeta) {
        # Este script puede estar dentro de la carpeta: se borra en segundo plano cuando termine.
        $orden = "timeout /t 3 /nobreak >nul & rmdir /s /q `"$Destino`""
        Start-Process cmd.exe -ArgumentList '/c', $orden -WindowStyle Hidden
      }
      Write-Host 'Carpeta y entrada de Aplicaciones eliminadas.'

      $nav = $null
      if (-not $SinNavegador -and $guardado.NavegadorRuta -and (Test-Path $guardado.NavegadorRuta)) {
        $nav = @{ Nombre = $guardado.NavegadorNombre; Ruta = $guardado.NavegadorRuta; Url = $guardado.NavegadorUrl }
      }
      $abierta = $false
      if ($nav) {
        Write-Host "Abriendo la página de extensiones en $($nav.Nombre). No toques el teclado unos segundos..."
        $abierta = Open-PaginaExtensiones $nav
      }
      Write-Host ''
      if (-not $abierta) {
        $url = if ($guardado.NavegadorUrl) { $guardado.NavegadorUrl } else { 'chrome://extensions (edge://, brave:// u opera:// según el navegador)' }
        Write-Host "Abre en tu navegador: $url"
      }
      $nombre = if ($guardado.NavegadorNombre) { $guardado.NavegadorNombre } else { 'el navegador' }
      Write-Host "Último paso, en $nombre (y en cualquier otro donde la hayas cargado):" -ForegroundColor Yellow
      Write-Host '  Busca la tarjeta "QuietRadianes-Extensión" y pulsa "Quitar" (el navegador no deja hacerlo desde fuera).'
      Write-Host '  Si dice que no se pudo cargar la extensión, también basta con pulsar "Quitar".'
      Write-Host 'La lista de CUFE guardada se va con la extensión.'
    }
  }
} catch {
  Write-Host ''
  Write-Host "No se pudo desinstalar: $($_.Exception.Message)" -ForegroundColor Red
  $fallo = $true
}
if (-not $SinPausa) { Write-Host ''; Read-Host 'Pulsa Enter para cerrar' | Out-Null }
if ($fallo) { exit 1 }

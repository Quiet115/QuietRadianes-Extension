# Instalador de QuietRadianes-Extensión. No necesita permisos de administrador.
# Copia la extensión a una carpeta fija, la registra en Configuración > Aplicaciones
# y abre la página de extensiones del navegador con una guía. El navegador exige que los pasos
# que autorizan la extensión (modo de desarrollador y cargarla) los haga la persona.
param(
  [string]$Navegador,   # chrome, edge, brave, opera u operagx; si no se indica, se pregunta
  [string]$Destino = (Join-Path $env:LOCALAPPDATA 'DescargaRadian'),
  [string]$App,         # lo pasa la aplicación (.exe): se instala ella y la carpeta queda ordenada
  [switch]$SinNavegador,
  [switch]$SinPausa
)
$ErrorActionPreference = 'Stop'
$EsperaFinal = 180   # segundos que quedan a la vista las instrucciones si no se detecta la extensión
try { $Host.UI.RawUI.WindowTitle = 'QuietRadianes-Extensión: trabajando' } catch { }   # la app la busca por este título
$Clave = 'DescargaRadianDIAN'
$Repo = 'Quiet115/QuietRadianes-Extension'
$Raiz = Split-Path $PSScriptRoot -Parent   # la carpeta donde están los .bat
$Origen = Join-Path $PSScriptRoot 'extension-chrome'
$Carpeta = Join-Path $Destino 'extension'
$Interno = Join-Path $Destino 'interno'
$NombreApp = 'QuietRadianes-Extension.exe'
$conApp = [bool]$App -or (Test-Path (Join-Path $Destino $NombreApp))
# Repetir la guía desde la carpeta instalada: la extensión ya está en su sitio.
if (-not (Test-Path (Join-Path $Origen 'manifest.json')) -and $PSScriptRoot -eq $Interno) { $Origen = $Carpeta }

# Navegadores compatibles que estén instalados en este equipo.
function Get-Navegadores {
  $pf = $env:ProgramFiles
  $pf86 = ${env:ProgramFiles(x86)}
  $local = $env:LOCALAPPDATA
  $arribaDerecha = 'Activa "Modo de desarrollador" (arriba a la derecha).'
  $cargar = 'Pulsa "Cargar descomprimida" (o "Cargar extensión sin empaquetar").'
  $todos = @(
    @{ Id = 'chrome'; Nombre = 'Google Chrome'; Exe = 'chrome.exe'; Url = 'chrome://extensions'; ProgId = 'ChromeHTML*'; Modo = $arribaDerecha; Cargar = $cargar
       Rutas = "$pf\Google\Chrome\Application\chrome.exe", "$pf86\Google\Chrome\Application\chrome.exe", "$local\Google\Chrome\Application\chrome.exe" },
    @{ Id = 'edge'; Nombre = 'Microsoft Edge'; Exe = 'msedge.exe'; Url = 'edge://extensions'; ProgId = 'MSEdgeHTM*'
       Modo = 'Activa "Modo de desarrollador" (columna izquierda, abajo; si no la ves, está en el menú de las tres rayas).'
       Cargar = 'Pulsa "Cargar desempaquetado" (o "Cargar descomprimida").'
       Rutas = "$pf86\Microsoft\Edge\Application\msedge.exe", "$pf\Microsoft\Edge\Application\msedge.exe" },
    @{ Id = 'brave'; Nombre = 'Brave'; Exe = 'brave.exe'; Url = 'brave://extensions'; ProgId = 'BraveHTML*'; Modo = $arribaDerecha; Cargar = $cargar
       Rutas = "$pf\BraveSoftware\Brave-Browser\Application\brave.exe", "$local\BraveSoftware\Brave-Browser\Application\brave.exe" },
    @{ Id = 'opera'; Nombre = 'Opera'; Url = 'opera://extensions'; ProgId = 'OperaStable*'; Modo = $arribaDerecha; Cargar = $cargar
       Rutas = "$local\Programs\Opera\opera.exe", "$local\Programs\Opera\launcher.exe", "$pf\Opera\opera.exe", "$pf\Opera\launcher.exe" },
    @{ Id = 'operagx'; Nombre = 'Opera GX'; Url = 'opera://extensions'; ProgId = 'Opera*GX*'; Modo = $arribaDerecha; Cargar = $cargar
       Rutas = "$local\Programs\Opera GX\opera.exe", "$local\Programs\Opera GX\launcher.exe", "$pf\Opera GX\opera.exe", "$pf\Opera GX\launcher.exe" },
    @{ Id = 'firefox'; Nombre = 'Mozilla Firefox'; Exe = 'firefox.exe'; Url = 'about:addons'; ProgId = 'FirefoxURL*'; Modo = ''; Cargar = ''
       Rutas = "$pf\Mozilla Firefox\firefox.exe", "$pf86\Mozilla Firefox\firefox.exe", "$local\Mozilla Firefox\firefox.exe" }
  )
  foreach ($n in $todos) {
    $rutas = @()
    if ($n.Exe) {
      foreach ($raiz in 'HKCU', 'HKLM') {
        try { $rutas += (Get-Item "${raiz}:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\$($n.Exe)" -ErrorAction Stop).GetValue('') } catch { }
      }
    }
    $ruta = $rutas + $n.Rutas | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
    if ($ruta) { $n.Ruta = $ruta; $n }
  }
}

# Muestra la lista y devuelve el elegido. Enter elige el navegador predeterminado.
function Select-Navegador([object[]]$lista, [string]$pedido, [bool]$preguntar) {
  if ($pedido) {
    $n = $lista | Where-Object { $_.Id -eq $pedido } | Select-Object -First 1
    if (-not $n) { throw "No encontré '$pedido' en este equipo. Opciones aquí: $(($lista | ForEach-Object { $_.Id }) -join ', ')." }
    return $n
  }
  if (-not $lista) { return $null }
  $progId = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\Shell\Associations\UrlAssociations\https\UserChoice' -ErrorAction SilentlyContinue).ProgId
  $defecto = 0
  for ($i = 0; $i -lt $lista.Count; $i++) { if ($progId -like $lista[$i].ProgId) { $defecto = $i } }

  Write-Host ''
  Write-Host '¿En qué navegador usas la DIAN?' -ForegroundColor Yellow
  for ($i = 0; $i -lt $lista.Count; $i++) {
    $marca = if ($progId -like $lista[$i].ProgId) { '  (predeterminado)' } else { '' }
    Write-Host "  $($i + 1). $($lista[$i].Nombre)$marca"
  }
  if (-not $preguntar) { return $lista[$defecto] }
  while ($true) {
    $r = (Read-Host "Escribe el número y pulsa Enter (solo Enter = $($lista[$defecto].Nombre))").Trim()
    if (-not $r) { return $lista[$defecto] }
    if ($r -match '^\d$' -and [int]$r -ge 1 -and [int]$r -le $lista.Count) { return $lista[[int]$r - 1] }
    Write-Host "Escribe un número del 1 al $($lista.Count)."
  }
}

# El portapapeles a veces está ocupado (por ejemplo, por Escritorio remoto): se insiste y nunca corta la instalación.
function Set-Portapapeles([string]$texto) {
  foreach ($vez in 1..8) { try { Set-Clipboard -Value $texto; return $true } catch { Start-Sleep -Milliseconds 400 } }
  $false
}

# Los navegadores ignoran las direcciones chrome:// que les pasa otro programa, así que se abre una ventana
# en blanco y se pega la dirección en su barra. Solo escribe si la ventana de delante es esa
# ventana en blanco: nunca sobre una página que ya tuvieras abierta.
function Open-PaginaExtensiones($nav, [string[]]$Extra = @()) {
  try {
    Add-Type -AssemblyName System.Windows.Forms
    if (-not ('Radian.Ventana' -as [type])) { Add-Type -Namespace Radian -Name Ventana -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool PostMessage(System.IntPtr h, uint msg, System.IntPtr w, System.IntPtr l);
[DllImport("user32.dll")] public static extern System.IntPtr GetForegroundWindow();
[DllImport("user32.dll")] public static extern bool ShowWindow(System.IntPtr h, int cmd);
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(System.IntPtr h, System.Text.StringBuilder s, int max);
'@ }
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
    if (-not (Set-Portapapeles $nav.Url)) { return $false }
    foreach ($teclas in '^l', '^v', '{ENTER}') {
      if ($teclas -ne '{ENTER}' -and -not (& $enBlanco)) { return $false }
      [System.Windows.Forms.SendKeys]::SendWait($teclas)
      Start-Sleep -Milliseconds 300
    }
    Start-Sleep -Milliseconds 700
    $script:ventanaNav = [Radian.Ventana]::GetForegroundWindow()   # la guía la señala aunque quede detrás
    return $true
  } catch {
    $script:errorAlAbrir = $_.Exception.Message
    return $false
  }
}

# Abre la carpeta que CONTIENE 'extension', con ella marcada, en una ventana pequeña abajo, lista para
# arrastrarla a la página. A la izquierda, salvo en Edge, que tiene ahí el interruptor de desarrollador.
# Devuelve esa ventana (para señalarla y cerrarla al terminar).
function Show-Carpeta([string]$carpeta, [IntPtr]$junto, [bool]$derecha) {
  $padre = Split-Path $carpeta -Parent
  $shell = New-Object -ComObject Shell.Application
  Start-Process explorer.exe "/select,`"$carpeta`""
  $v = $null
  foreach ($i in 1..24) {
    Start-Sleep -Milliseconds 250
    $v = $shell.Windows() | Where-Object { try { $_.Document.Folder.Self.Path -in $padre, $carpeta } catch { $false } } | Select-Object -First 1
    if ($v) { break }
  }
  if (-not $v) { Add-Registro 'no encontré la ventana de la carpeta'; return $null }
  Add-Registro "la ventana de la carpeta muestra: $($v.Document.Folder.Self.Path)"
  # En algún equipo se abre por dentro de 'extension': desde ahí no se puede arrastrar, así que se sube un nivel.
  if ($v.Document.Folder.Self.Path -eq $carpeta) {
    $v.Navigate($padre)
    foreach ($i in 1..20) { Start-Sleep -Milliseconds 200; if (-not $v.Busy -and $v.Document.Folder.Self.Path -eq $padre) { break } }
  }
  try { $v.Document.SelectItem($v.Document.Folder.ParseName((Split-Path $carpeta -Leaf)), 29) } catch { }
  try {
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing
    if (-not ('Radian.Colocar' -as [type])) { Add-Type -Namespace Radian -Name Colocar -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
[DllImport("user32.dll")] public static extern bool ShowWindow(System.IntPtr h, int cmd);
[DllImport("user32.dll")] public static extern bool SetWindowPos(System.IntPtr h, System.IntPtr after, int x, int y, int cx, int cy, uint flags);
'@ }
    [void][Radian.Colocar]::SetProcessDPIAware()
    $g = [System.Drawing.Graphics]::FromHwnd([IntPtr]::Zero); $escala = $g.DpiX / 96; $g.Dispose()
    $zona = if ($junto -ne [IntPtr]::Zero) { [System.Windows.Forms.Screen]::FromHandle($junto).WorkingArea } else { [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea }
    $ancho = [int][Math]::Min(640 * $escala, $zona.Width * 0.5)
    $alto = [int][Math]::Min(400 * $escala, $zona.Height * 0.5)
    $h = [IntPtr][long]$v.HWND
    [void][Radian.Colocar]::ShowWindow($h, 9)   # restaurar, por si salió maximizada
    $x = if ($derecha) { $zona.Right - $ancho - 16 } else { $zona.X + 16 }
    [void][Radian.Colocar]::SetWindowPos($h, [IntPtr]::Zero, $x, $zona.Bottom - $alto - 16, $ancho, $alto, 0x0040)
  } catch { Add-Registro "no pude colocar la ventana de la carpeta: $($_.Exception.Message)" }
  $v
}

# Perfiles de Chrome, Edge o Brave de este usuario: cada uno carga sus extensiones por separado.
# De los ajustes solo se leen el nombre y la cuenta de cada perfil (para elegirlo) y si ya tiene esta carpeta.
function Get-Perfiles($nav, [string]$carpeta) {
  $sub = @{ chrome = 'Google\Chrome\User Data'; edge = 'Microsoft\Edge\User Data'; brave = 'BraveSoftware\Brave-Browser\User Data' }[$nav.Id]
  if (-not $sub) { return }
  $raiz = Join-Path $env:LOCALAPPDATA $sub
  $dirs = @(Get-ChildItem $raiz -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq 'Default' -or $_.Name -match '^Profile \d+$' } |
      Sort-Object { [int]('0' + ($_.Name -replace '\D', '')) })
  $datos = $null
  try { $datos = (Get-Content (Join-Path $raiz 'Local State') -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json).profile.info_cache } catch { }
  $marca = '"path":"' + $carpeta.Replace('\', '\\') + '"'
  foreach ($d in $dirs) {
    $info = if ($datos) { $datos.($d.Name) }
    if ($datos -and -not $info) { continue }   # carpeta de un perfil borrado
    $tiene = $false
    foreach ($archivo in 'Secure Preferences', 'Preferences') {
      try { if ([IO.File]::ReadAllText((Join-Path $d.FullName $archivo)).IndexOf($marca, [StringComparison]::OrdinalIgnoreCase) -ge 0) { $tiene = $true } } catch { }
    }
    [pscustomobject]@{
      Dir = $d.Name
      Nombre = if ($info.name) { $info.name } else { $d.Name }
      Cuenta = "$($info.user_name)"
      Tiene = $tiene
    }
  }
}

# Pregunta en cuáles instalar. Solo Enter = todos los que todavía no la tienen.
function Select-Perfiles([object[]]$perfiles, [string]$navegador) {
  Write-Host ''
  Write-Host "$navegador tiene $($perfiles.Count) perfiles. ¿En cuáles la instalo?" -ForegroundColor Yellow
  for ($i = 0; $i -lt $perfiles.Count; $i++) {
    $p = $perfiles[$i]
    $cuenta = if ($p.Cuenta) { "  <$($p.Cuenta)>" } else { '' }
    $ya = if ($p.Tiene) { '  [ya la tiene]' } else { '' }
    Write-Host "  $($i + 1). $($p.Nombre)$cuenta$ya"
  }
  $faltan = @($perfiles | Where-Object { -not $_.Tiene })
  $defecto = if ($faltan) { "solo Enter = todos los que faltan ($($faltan.Count))" } else { 'solo Enter = ninguno, ya la tienen todos' }
  while ($true) {
    $r = (Read-Host "Escribe los números separados por comas ($defecto)").Trim()
    if (-not $r) { return $faltan }
    $numeros = @($r -split '[,\s]+' | Where-Object { $_ })
    if (-not ($numeros | Where-Object { $_ -notmatch '^\d+$' -or [int]$_ -lt 1 -or [int]$_ -gt $perfiles.Count })) {
      return @($numeros | ForEach-Object { [int]$_ } | Sort-Object -Unique | ForEach-Object { $perfiles[$_ - 1] })
    }
    Write-Host "Usa números del 1 al $($perfiles.Count), por ejemplo: 1,3,4"
  }
}

# ¿El navegador ya anotó que carga esta carpeta? No depende de lo que se vea en pantalla ni del idioma.
# (El navegador guarda sus ajustes unos segundos después de cargarla.)
function Test-Cargada($nav, [string]$carpeta, [string]$perfilDir) {
  $raiz = @{
    chrome = "$env:LOCALAPPDATA\Google\Chrome\User Data"; edge = "$env:LOCALAPPDATA\Microsoft\Edge\User Data"
    brave = "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\User Data"
    opera = "$env:APPDATA\Opera Software\Opera Stable"; operagx = "$env:APPDATA\Opera Software\Opera GX Stable"
  }[$nav.Id]
  if (-not $raiz) { return $false }
  $dirs = if ($perfilDir) { @(Join-Path $raiz $perfilDir) } else {
    @($raiz) + @(Get-ChildItem $raiz -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^(Default|Profile \d+)$' } | ForEach-Object { $_.FullName })
  }
  $marca = '"path":"' + $carpeta.Replace('\', '\\') + '"'
  foreach ($d in $dirs) {
    foreach ($archivo in 'Secure Preferences', 'Preferences') {
      try { if ([IO.File]::ReadAllText((Join-Path $d $archivo)).IndexOf($marca, [StringComparison]::OrdinalIgnoreCase) -ge 0) { return $true } } catch { }
    }
  }
  $false
}

# Anota lo que pasó en instalacion.log (queda en este equipo; no se envía a ningún sitio).
function Add-Registro([string]$texto) {
  try { Add-Content $script:Bitacora "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')  $texto" -Encoding UTF8 } catch { }
}
$Bitacora = Join-Path $(if ($conApp) { $Interno } else { $Destino }) 'instalacion.log'

# Con la aplicación, a la vista quedan solo ella y la carpeta 'extension'; lo demás va en 'interno'.
function Set-CarpetaOrdenada {
  New-Item -ItemType Directory $Interno -Force | Out-Null
  (Get-Item $Interno -Force).Attributes = 'Directory, Hidden'
  if ($PSScriptRoot -ne $Interno) {
    foreach ($f in 'Instalar.ps1', 'Actualizar.ps1', 'Desinstalar.ps1', 'Guia.ps1') {
      Copy-Item (Join-Path $PSScriptRoot $f) (Join-Path $Interno $f) -Force
    }
  }
  $exe = Join-Path $Destino $NombreApp
  if ($App -and $App -ne $exe) {
    # Si es la que está abierta ahora, ya es la misma: no hace falta copiarla.
    try { Copy-Item $App $exe -Force; Unblock-File $exe } catch { if (-not (Test-Path $exe)) { throw } }
  }
  # Restos de instalaciones anteriores con .bat
  foreach ($f in 'Desinstalar.bat', 'Actualizar.bat', 'Desinstalar.ps1', 'Actualizar.ps1') {
    $viejo = Join-Path $Destino $f
    if (Test-Path $viejo) { Remove-Item $viejo -Force }
  }
  foreach ($f in 'instalacion.log', 'extension.anterior') {
    $viejo = Join-Path $Destino $f
    if ((Test-Path $viejo) -and -not (Test-Path (Join-Path $Interno $f))) { Move-Item $viejo $Interno -Force }
  }
  $shell = New-Object -ComObject WScript.Shell
  foreach ($donde in [Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('Programs')) {
    $acceso = $shell.CreateShortcut((Join-Path $donde 'QuietRadianes-Extensión.lnk'))
    $acceso.TargetPath = $exe
    $acceso.Description = 'Instalar, actualizar o quitar QuietRadianes-Extensión'
    $acceso.Save()
  }
}

try {
  Write-Host ''
  Write-Host '== QuietRadianes-Extensión: instalación ==' -ForegroundColor Green

  if (-not (Test-Path (Join-Path $Origen 'manifest.json'))) {
    throw "No encuentro la carpeta 'extension-chrome' junto a este instalador. Descomprime el ZIP completo y ejecuta Instalar.bat desde ahí."
  }
  $version = (Get-Content (Join-Path $Origen 'manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json).version

  $nav = $null
  if (-not $SinNavegador) {
    $nav = Select-Navegador @(Get-Navegadores) $Navegador (-not $SinPausa)
    if ($nav) { Write-Host "Elegido: $($nav.Nombre)" -ForegroundColor Green }
  }

  # 1. Copiar archivos (si ya había una instalación, se reemplaza)
  $yaEstaba = Test-Path (Join-Path $Carpeta 'manifest.json')
  if ($Origen -ne $Carpeta) {
    if (Test-Path $Carpeta) { Remove-Item $Carpeta -Recurse -Force }
    New-Item -ItemType Directory -Path $Carpeta -Force | Out-Null
    Copy-Item (Join-Path $Origen '*') $Carpeta -Recurse -Force
  }
  if ($conApp) { Set-CarpetaOrdenada }
  else {
    # En la carpeta instalada solo se ven los .bat: los guiones quedan ocultos para que no se abran por error.
    foreach ($f in 'Desinstalar.ps1', 'Actualizar.ps1') {
      $copia = Join-Path $Destino $f
      Copy-Item (Join-Path $PSScriptRoot $f) $copia -Force
      (Get-Item $copia -Force).Attributes = 'Hidden'
    }
    foreach ($f in 'Desinstalar.bat', 'Actualizar.bat') { Copy-Item (Join-Path $Raiz $f) $Destino -Force }
  }
  Write-Host "Extensión $version copiada a: $Carpeta"
  # Si algún navegador la tenía cargada desde otra carpeta, esa copia también se pone al día.
  try { & (Join-Path $PSScriptRoot 'Actualizar.ps1') -Destino $Destino -SoloNavegadores } catch { }
  Add-Registro "--- instalación $version; Windows $([Environment]::OSVersion.Version); PowerShell $($ExecutionContext.SessionState.LanguageMode); navegador: $($nav.Id)"

  # 2. Registrar en Configuración > Aplicaciones (solo para este usuario)
  $reg = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\$Clave"
  New-Item -Path $reg -Force | Out-Null
  Set-ItemProperty $reg DisplayName 'QuietRadianes-Extensión'
  Set-ItemProperty $reg DisplayVersion $version
  Set-ItemProperty $reg InstallLocation $Destino
  $guiones = if ($conApp) { $Interno } else { $Destino }
  Set-ItemProperty $reg UninstallString "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$(Join-Path $guiones 'Desinstalar.ps1')`""
  Set-ItemProperty $reg NoModify 1 -Type DWord
  Set-ItemProperty $reg NoRepair 1 -Type DWord
  if ($nav) {   # para que el desinstalador abra el mismo navegador
    Set-ItemProperty $reg NavegadorNombre $nav.Nombre
    Set-ItemProperty $reg NavegadorRuta $nav.Ruta
    Set-ItemProperty $reg NavegadorUrl $nav.Url
  }

  # Actualización automática (solo con la aplicación, que es la que puede hacerlo sin ventanas)
  if ($conApp -and -not $SinPausa) {
    try { & (Join-Path $PSScriptRoot 'Actualizar.ps1') -Destino $Destino -SoloAutomatica } catch { Add-Registro "no pude preparar la actualización automática: $($_.Exception.Message)" }
  }

  # Firefox no carga carpetas: instala el complemento firmado por Mozilla, con un clic en "Añadir".
  if ($nav -and $nav.Id -eq 'firefox') {
    $xpi = Join-Path $(if ($conApp) { $Interno } else { $Destino }) 'QuietRadianes-Extension.xpi'
    Write-Host ''
    Write-Host 'Descargando el complemento firmado para Firefox...'
    try {
      [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
      Invoke-WebRequest "https://github.com/$Repo/releases/latest/download/QuietRadianes-Extension.xpi" -OutFile $xpi -UseBasicParsing
    } catch {
      Add-Registro "no se pudo bajar el complemento de Firefox: $($_.Exception.Message)"
      throw 'No pude descargar el complemento de Firefox. Revisa la conexión a internet y vuelve a intentarlo.'
    }
    Start-Process $nav.Ruta -ArgumentList "`"$xpi`""
    Add-Registro 'complemento abierto en Firefox'
    Write-Host ''
    Write-Host 'En Firefox, pulsa "Añadir" en el aviso que aparece. Eso es todo.' -ForegroundColor Yellow
    Write-Host 'Después entra a la DIAN: el panel aparece en Documentos recibidos.'
    $resultado = ''
  }
  else {

  # 3. Con varios perfiles, se elige en cuáles: se repiten los mismos pasos en cada uno
  $perfiles = @($null)   # sin elegir perfil
  if ($nav -and -not $SinPausa) {
    $hay = @(Get-Perfiles $nav $Carpeta)
    if ($hay.Count -gt 1) {
      $perfiles = @(Select-Perfiles $hay $nav.Nombre)
      Add-Registro "perfiles: $($hay.Count); elegidos: $(($perfiles | ForEach-Object { $_.Dir }) -join ', ')"
    }
  }
  $varios = $perfiles.Count -gt 1

  Write-Host ''
  if (-not $nav -and -not $SinNavegador) {
    Write-Host 'No encontré Chrome, Edge, Brave, Opera ni Opera GX. Firefox todavía no es compatible.' -ForegroundColor Yellow
  }
  if ($yaEstaba) {
    Write-Host 'Ya estaba instalada: donde ya la tengas, en la tarjeta "QuietRadianes-Extensión" pulsa la flecha circular (recargar).' -ForegroundColor Yellow
  }
  $nombre = if ($nav) { $nav.Nombre } else { 'tu navegador' }
  $modo = if ($nav) { $nav.Modo } else { 'Activa "Modo de desarrollador".' }
  $cargar = if ($nav) { $nav.Cargar } else { 'Pulsa "Cargar descomprimida".' }
  if ($perfiles.Count) {
    Write-Host "Tu parte en $nombre$(if ($varios) { ', en cada perfil' }) (no deja que un programa la haga):" -ForegroundColor Yellow
    Write-Host "  1. $modo Si ya está activado, pasa al 2."
    Write-Host '  2. Arrastra la carpeta "extension" (en la ventana de archivos que se abrió) hasta esa página y suéltala.' -ForegroundColor White
    Write-Host ''
    Write-Host "  Otra forma: $cargar En la ventana, pulsa Ctrl+V en el campo de la carpeta y `"Seleccionar carpeta`"."
    Write-Host '  Si dice "Falta el archivo de manifiesto", elegiste otra carpeta: pulsa Cancelar y arrastra "extension".'
  } else {
    Write-Host "No hay perfiles por instalar en $nombre." -ForegroundColor Green
    $resultado = 'ya'
  }

  $pendientes = @()
  for ($i = 0; $i -lt $perfiles.Count; $i++) {
    $perfil = $perfiles[$i]
    $etiqueta = if ($varios) { "Perfil $($i + 1) de $($perfiles.Count): $($perfil.Nombre)" } else { '' }
    $extra = @(if ($perfil) { '--profile-directory="' + $perfil.Dir + '"' })
    $perfilDir = if ($perfil) { $perfil.Dir } else { '' }
    $estabaCargada = [bool]($nav -and (Test-Cargada $nav $Carpeta $perfilDir))

    # Abrir la página de extensiones y dejar la ruta en el portapapeles
    $abierta = $false
    $script:ventanaNav = [IntPtr]::Zero
    if ($nav) {
      Write-Host ''
      if ($etiqueta) { Write-Host "== $etiqueta ==" -ForegroundColor Green }
      Write-Host "Abriendo la página de extensiones en $($nav.Nombre). No toques el teclado unos segundos..."
      $abierta = Open-PaginaExtensiones $nav $extra
      Add-Registro "página de extensiones abierta sola: $abierta $script:errorAlAbrir"
      if (-not $abierta) { Write-Host "No pude abrir la página sola: escribe $($nav.Url) en la barra de direcciones." -ForegroundColor Yellow }
    }
    [void](Set-Portapapeles $Carpeta)
    # La carpeta, abierta y marcada: arrastrarla a la página evita buscarla en la ventana de elegir carpeta.
    $explorador = $null
    if ($nav -and -not $SinPausa) {
      try { $explorador = Show-Carpeta $Carpeta $ventanaNav ($nav.Id -eq 'edge') } catch { Add-Registro "no pude abrir la carpeta: $($_.Exception.Message)" }
    }

    # Guía con flecha mientras la persona hace sus pasos
    if ($nav -and -not $SinPausa) {
      $resultado = ''
      $guia = Join-Path $PSScriptRoot 'Guia.ps1'
      if (Test-Path $guia) {
        Write-Host ''
        Write-Host "Sigue la flecha en $($nav.Nombre). $(if ($varios) { 'Para saltar este perfil' } else { 'Para quitarla' }), pulsa Enter en esta ventana." -ForegroundColor Green
        try {
          # Se descartan teclas pendientes: un Enter atrasado quitaría la guía antes de verla.
          try { while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) } } catch { }
          . $guia
          $enCarpeta = if ($explorador) { [IntPtr][long]$explorador.HWND } else { [IntPtr]::Zero }
          $resultado = Show-GuiaExtension $nav $Carpeta -Registro $Bitacora -VentanaNav $ventanaNav -VentanaCarpeta $enCarpeta -Perfil $etiqueta -PerfilDir $perfilDir
          # Ya cargada: la ventana de la carpeta sobra.
          if ($resultado -in 'listo', 'ya' -and $explorador) { try { $explorador.Quit() } catch { } }
        } catch {
          Add-Registro "la guía falló: $($_.Exception.Message)"
          Write-Host 'No pude mostrar la flecha; sigue los pasos de arriba.' -ForegroundColor Yellow
        }
      } else { Add-Registro 'no está Guia.ps1 junto al instalador' }
      Add-Registro "resultado de la guía: $resultado"
      # "Ya la tiene" se confirma en los ajustes de ese perfil: la guía pudo ver la tarjeta de otra ventana.
      if ($perfil -and $resultado -eq 'ya' -and -not (@(Get-Perfiles $nav $Carpeta) | Where-Object { $_.Dir -eq $perfil.Dir -and $_.Tiene })) {
        $resultado = ''
        Add-Registro "no confirmado en $($perfil.Dir)"
      }
      if ($resultado -eq 'ya') {
        Write-Host 'Ya aparece cargada aquí. Si la tarjeta es de otra carpeta, pulsa "Quitar" y cárgala de nuevo.' -ForegroundColor Yellow
      }
      if ($resultado -notin 'listo', 'ya') { $pendientes += $(if ($perfil) { $perfil.Nombre } else { $nav.Nombre }) }
      if ($i -lt $perfiles.Count - 1) {
        if ($resultado -eq 'tiempo') { $pendientes += @($perfiles[($i + 1)..($perfiles.Count - 1)] | ForEach-Object { $_.Nombre }); break }
        # Se cierra la ventana de este perfil (la que abrió el instalador) antes de seguir con el siguiente:
        # si quedara abierta, la guía podría confundirla con la del siguiente.
        if ($ventanaNav -ne [IntPtr]::Zero) { [void][Radian.Ventana]::PostMessage($ventanaNav, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero) }
        if ($explorador) { try { $explorador.Quit() } catch { } }
        Start-Sleep -Milliseconds 600
      }
    }
  }
  if ($varios) {
    Write-Host ''
    if ($pendientes) {
      Write-Host "Quedaron sin instalar: $($pendientes -join ', '). Para hacerlos, vuelve a pulsar Instalar y elige Chrome." -ForegroundColor Yellow
      $resultado = ''
    } else { Write-Host "Instalada en los $($perfiles.Count) perfiles." -ForegroundColor Green; $resultado = 'listo' }
  }

  Write-Host ''
  Write-Host "La ruta de la carpeta es: $Carpeta"
  if ($conApp) {
    Write-Host 'Para actualizar, quitarla o añadirla en otro navegador o perfil: abre "QuietRadianes-Extensión" (icono del escritorio).'
  } else {
    Write-Host 'Para quitarla: Configuración > Aplicaciones > "QuietRadianes-Extensión", o ejecuta Desinstalar.bat.'
    Write-Host 'Para actualizar: ejecuta Actualizar.bat (en la misma carpeta de instalación).'
    Write-Host 'Para usarla en otro navegador: ejecuta Instalar.bat otra vez y elige ese.'
  }
  if ($nav -and -not $SinPausa) { Write-Host 'Cuando se inicie sesión en la DIAN, el panel aparece en Documentos recibidos.' -ForegroundColor Green }
  }   # fin de los navegadores que cargan la carpeta
} catch {
  Write-Host ''
  Write-Host "No se pudo instalar: $($_.Exception.Message)" -ForegroundColor Red
  $fallo = $true
}
if (-not $SinPausa) {
  Write-Host ''
  if ($fallo) { Read-Host 'Pulsa Enter para cerrar' | Out-Null }
  else {
    # Si no se vio la extensión cargada, se dejan un rato las instrucciones a la vista. La ventana se cierra
    # sola en cuanto el navegador la anote, o pasado ese rato: no se queda abierta.
    if ($resultado -notin 'listo', 'ya') {
      Write-Host "Esta ventana se cierra sola cuando la extensión quede cargada, o en $([int]($EsperaFinal / 60)) minutos. Enter la cierra ya." -ForegroundColor Yellow
      try { while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) } } catch { }
      $fin = (Get-Date).AddSeconds($EsperaFinal)
      while ((Get-Date) -lt $fin) {
        if ($nav -and -not $varios -and -not $estabaCargada -and (Test-Cargada $nav $Carpeta $perfilDir)) {
          Write-Host 'Ya quedó cargada.' -ForegroundColor Green
          if ($explorador) { try { $explorador.Quit() } catch { } }
          break
        }
        try { if ([Console]::KeyAvailable -and [Console]::ReadKey($true).Key -eq 'Enter') { break } } catch { }
        Start-Sleep -Seconds 1
      }
    }
    Write-Host ''
    Write-Host '¡Gracias por confiar en mí e instalarme!' -ForegroundColor Green
    foreach ($s in 5..1) { Write-Host -NoNewline "`rEsta ventana se cierra en $s... "; Start-Sleep -Seconds 1 }
    Write-Host ''
  }
}
if ($fallo) { exit 1 }

# Actualizador de QuietRadianes-Extensión: baja la última versión publicada en GitHub y reemplaza
# los archivos de la carpeta de instalación. Después, la extensión te ofrece "Aplicar ahora"
# se recarga sola la próxima vez que se abra Documentos recibidos (o al reiniciar el navegador).
# Si en este equipo todavía no está instalada, la descarga y la instala.
param(
  [string]$Destino = (Join-Path $env:LOCALAPPDATA 'DescargaRadian'),
  [string]$ZipLocal,   # opcional: actualizar desde un ZIP ya descargado (sin internet)
  [switch]$Si,
  [switch]$SinNavegador,   # se pasa al instalador cuando aún no está instalada
  [switch]$SinPausa
)
$ErrorActionPreference = 'Stop'
try { $Host.UI.RawUI.WindowTitle = 'QuietRadianes-Extensión: trabajando' } catch { }   # la app la busca por este título
$Repo = 'Quiet115/QuietRadianes-Extension'
$NombreExtension = 'QuietRadianes-Extensión'
$Carpeta = Join-Path $Destino 'extension'
$Interno = Join-Path $Destino 'interno'
$conApp = Test-Path (Join-Path $Destino 'QuietRadianes-Extension.exe')   # carpeta ordenada por la aplicación
$trabajo = Join-Path ([IO.Path]::GetTempPath()) ('radian-' + [Guid]::NewGuid().ToString('N'))

function Confirmar($pregunta) {
  if ($Si) { return $true }
  return ((Read-Host $pregunta) -match '^[sSyY]')
}

try {
& {   # bloque propio: los 'return' salen de aquí sin saltarse la pausa final
  Write-Host ''
  Write-Host '== QuietRadianes-Extensión: actualización ==' -ForegroundColor Green
  $manifiestoActual = Join-Path $Carpeta 'manifest.json'
  $instalada = Test-Path $manifiestoActual
  $actual = if ($instalada) { [version](Get-Content $manifiestoActual -Raw -Encoding UTF8 | ConvertFrom-Json).version } else { [version]'0.0' }
  # Los guiones de la carpeta instalada se mantienen ocultos (las versiones anteriores los dejaban a la vista).
  Get-ChildItem $Destino -Filter *.ps1 -Force -ErrorAction SilentlyContinue | ForEach-Object { $_.Attributes = 'Hidden' }
  if (-not $instalada) { Write-Host 'En este equipo todavía no está instalada: la descargo y la instalo.' -ForegroundColor Yellow }
  New-Item -ItemType Directory -Path $trabajo -Force | Out-Null

  $zip = $null
  if ($ZipLocal) {
    if (-not (Test-Path $ZipLocal)) { throw "No existe el archivo: $ZipLocal" }
    $zip = $ZipLocal
  } else {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $cabecera = @{ 'User-Agent' = 'DescargaRadianDIAN-Actualizador' }
    Write-Host "Consultando la última versión en github.com/$Repo ..."
    try {
      $rel = Invoke-RestMethod "https://api.github.com/repos/$Repo/releases/latest" -Headers $cabecera
    } catch {
      # Sin internet y sin instalar: sirve la carpeta completa si vino junto a este archivo.
      $local = Join-Path $PSScriptRoot 'Instalar.ps1'
      if (-not $instalada -and (Test-Path $local) -and (Test-Path (Join-Path $PSScriptRoot 'extension-chrome\manifest.json'))) {
        Write-Host 'No pude consultar GitHub: instalo la versión que viene en esta carpeta.'
        & $local -Destino $Destino -SinNavegador:$SinNavegador -SinPausa:$SinPausa
        $script:yaEnPantalla = $true
        return
      }
      throw 'No pude consultar GitHub (sin internet o todavía no hay versiones publicadas).'
    }
    if ($rel.tag_name -notmatch '^v?\d+(\.\d+){1,3}$') { throw "Etiqueta de versión no válida: $($rel.tag_name)" }
    $tag = $rel.tag_name
    if ([version]($tag -replace '^v', '') -le $actual) { Write-Host "Ya tienes la última versión ($actual)."; return }
    $url = "https://github.com/$Repo/archive/refs/tags/$tag.zip"
    $pregunta = if ($instalada) {
      Write-Host "Hay una versión nueva: $tag (tienes la $actual)."
      "Se descargará de $url y reemplazará los archivos instalados. ¿Continuar? (S/N)"
    } else { "Se descargará de $url y se instalará en este equipo. ¿Continuar? (S/N)" }
    if (-not (Confirmar $pregunta)) {
      Write-Host 'Cancelado, no se cambió nada.'; return
    }
    $zip = Join-Path $trabajo 'nueva.zip'
    Invoke-WebRequest $url -OutFile $zip -UseBasicParsing -Headers $cabecera
  }

  # Mirar qué trae el ZIP antes de tocar nada
  $sacado = Join-Path $trabajo 'zip'
  Expand-Archive $zip -DestinationPath $sacado -Force
  $man = Get-ChildItem $sacado -Recurse -Filter manifest.json | Where-Object { $_.Directory.Name -eq 'extension-chrome' } | Select-Object -First 1
  if (-not $man) { throw "El ZIP no contiene la carpeta 'extension-chrome'." }
  $datos = Get-Content $man.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
  if ($datos.name -ne $NombreExtension) { throw 'El ZIP no parece ser esta extensión; no se cambió nada.' }
  $nueva = [version]$datos.version
  if ($nueva -le $actual) { Write-Host "El ZIP trae la versión $nueva y ya tienes la $actual. No se cambió nada."; return }
  if (-not $instalada) {
    $instalador = Join-Path $man.Directory.Parent.FullName 'Instalar.ps1'
    if (-not (Test-Path $instalador)) { throw 'El ZIP no trae el instalador.' }
    & $instalador -Destino $Destino -SinNavegador:$SinNavegador -SinPausa:$SinPausa
    $script:yaEnPantalla = $true   # el instalador ya hizo su propia pausa
    return
  }
  if ($ZipLocal -and -not (Confirmar "El ZIP trae la versión $nueva (tienes la $actual). ¿Reemplazar los archivos instalados? (S/N)")) {
    Write-Host 'Cancelado, no se cambió nada.'; return
  }

  # Reemplazar, con copia de seguridad de la versión anterior
  $respaldo = Join-Path $(if ($conApp) { $Interno } else { $Destino }) 'extension.anterior'
  if (Test-Path $respaldo) { Remove-Item $respaldo -Recurse -Force }
  Move-Item $Carpeta $respaldo
  try {
    New-Item -ItemType Directory -Path $Carpeta -Force | Out-Null
    Copy-Item (Join-Path $man.Directory.FullName '*') $Carpeta -Recurse -Force
  } catch {
    if (Test-Path $Carpeta) { Remove-Item $Carpeta -Recurse -Force }
    Move-Item $respaldo $Carpeta
    throw
  }
  # Guiones (junto a la extensión dentro del ZIP) y .bat (en la raíz del ZIP). El propio Actualizar.ps1 va al final.
  $guiones = $man.Directory.Parent.FullName
  if ($conApp) {
    foreach ($f in 'Instalar.ps1', 'Desinstalar.ps1', 'Guia.ps1', 'Actualizar.ps1') {
      $origen = Join-Path $guiones $f
      if (Test-Path $origen) { Copy-Item $origen (Join-Path $Interno $f) -Force }
    }
  } else {
  foreach ($f in 'Desinstalar.ps1', 'Actualizar.ps1') {
    $origen = Join-Path $guiones $f
    if (Test-Path $origen) {
      $copia = Join-Path $Destino $f
      Copy-Item $origen $copia -Force
      (Get-Item $copia -Force).Attributes = 'Hidden'
    }
  }
  # Actualizar.bat solo se copia si falta: es el que se está ejecutando y no conviene cambiarlo por debajo.
  foreach ($f in 'Desinstalar.bat', 'Actualizar.bat') {
    $origen = Join-Path (Split-Path $guiones -Parent) $f
    $copia = Join-Path $Destino $f
    if ((Test-Path $origen) -and ($f -ne 'Actualizar.bat' -or -not (Test-Path $copia))) { Copy-Item $origen $copia -Force }
  }
  }
  $reg = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\DescargaRadianDIAN'
  if (Test-Path $reg) { Set-ItemProperty $reg DisplayVersion "$nueva" }

  Write-Host ''
  Write-Host "Listo: versión $nueva instalada (la anterior quedó en $respaldo)." -ForegroundColor Green
  Write-Host 'No tienes que hacer nada más: la extensión se recarga sola cuando se abra Documentos recibidos'
  Write-Host 'en la DIAN (o al cerrar y volver a abrir el navegador).'
}
} catch {
  Write-Host ''
  Write-Host "No se pudo actualizar: $($_.Exception.Message)" -ForegroundColor Red
  $fallo = $true
} finally {
  if (Test-Path $trabajo) { Remove-Item $trabajo -Recurse -Force -ErrorAction SilentlyContinue }
}
if (-not $SinPausa -and -not $yaEnPantalla) { Write-Host ''; Read-Host 'Pulsa Enter para cerrar' | Out-Null }
if ($fallo) { exit 1 }

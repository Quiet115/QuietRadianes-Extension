# Actualizador de Descarga RADIAN DIAN: baja la última versión publicada en GitHub y reemplaza
# los archivos de la carpeta de instalación. Después, la extensión te ofrece "Aplicar ahora"
# la próxima vez que abras la DIAN (o la recargas a mano en la página de extensiones).
param(
  [string]$Destino = (Join-Path $env:LOCALAPPDATA 'DescargaRadian'),
  [string]$ZipLocal,   # opcional: actualizar desde un ZIP ya descargado (sin internet)
  [switch]$Si,
  [switch]$SinPausa
)
$ErrorActionPreference = 'Stop'
$Repo = 'Quiet115/descarga-radian-dian'
$NombreExtension = 'Descarga RADIAN DIAN'
$Carpeta = Join-Path $Destino 'extension'
$trabajo = Join-Path ([IO.Path]::GetTempPath()) ('radian-' + [Guid]::NewGuid().ToString('N'))

function Confirmar($pregunta) {
  if ($Si) { return $true }
  return ((Read-Host $pregunta) -match '^[sSyY]')
}

try {
& {   # bloque propio: los 'return' salen de aquí sin saltarse la pausa final
  Write-Host ''
  Write-Host '== Descarga RADIAN DIAN: actualización ==' -ForegroundColor Green
  $manifiestoActual = Join-Path $Carpeta 'manifest.json'
  if (-not (Test-Path $manifiestoActual)) { throw 'No encuentro la extensión instalada. Ejecuta primero Instalar.bat.' }
  $actual = [version](Get-Content $manifiestoActual -Raw -Encoding UTF8 | ConvertFrom-Json).version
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
      throw 'No pude consultar GitHub (sin internet o todavía no hay versiones publicadas).'
    }
    if ($rel.tag_name -notmatch '^v?\d+(\.\d+){1,3}$') { throw "Etiqueta de versión no válida: $($rel.tag_name)" }
    $tag = $rel.tag_name
    if ([version]($tag -replace '^v', '') -le $actual) { Write-Host "Ya tienes la última versión ($actual)."; return }
    $url = "https://github.com/$Repo/archive/refs/tags/$tag.zip"
    Write-Host "Hay una versión nueva: $tag (tienes la $actual)."
    if (-not (Confirmar "Se descargará de $url y reemplazará los archivos instalados. ¿Continuar? (S/N)")) {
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
  if ($ZipLocal -and -not (Confirmar "El ZIP trae la versión $nueva (tienes la $actual). ¿Reemplazar los archivos instalados? (S/N)")) {
    Write-Host 'Cancelado, no se cambió nada.'; return
  }

  # Reemplazar, con copia de seguridad de la versión anterior
  $respaldo = Join-Path $Destino 'extension.anterior'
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
  # Scripts de la raíz del ZIP (el propio Actualizar.ps1 va al final)
  $raiz = $man.Directory.Parent.FullName
  foreach ($f in 'Desinstalar.ps1', 'Desinstalar.bat', 'Actualizar.bat', 'Actualizar.ps1') {
    $origen = Join-Path $raiz $f
    if (Test-Path $origen) { Copy-Item $origen $Destino -Force }
  }
  $reg = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\DescargaRadianDIAN'
  if (Test-Path $reg) { Set-ItemProperty $reg DisplayVersion "$nueva" }

  Write-Host ''
  Write-Host "Listo: versión $nueva instalada (la anterior quedó en $respaldo)." -ForegroundColor Green
  Write-Host 'Para estrenarla: abre la DIAN y pulsa "Aplicar ahora" en el panel, o recarga la extensión'
  Write-Host 'en la página de extensiones del navegador (flecha circular). Luego F5 en la página de la DIAN.'
}
} catch {
  Write-Host ''
  Write-Host "No se pudo actualizar: $($_.Exception.Message)" -ForegroundColor Red
  $fallo = $true
} finally {
  if (Test-Path $trabajo) { Remove-Item $trabajo -Recurse -Force -ErrorAction SilentlyContinue }
}
if (-not $SinPausa) { Write-Host ''; Read-Host 'Pulsa Entrar para cerrar' | Out-Null }
if ($fallo) { exit 1 }

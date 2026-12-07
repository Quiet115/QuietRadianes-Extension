# Arma el paquete para Firefox a partir de la extensión de Chrome: los mismos archivos, con el manifiesto
# adaptado. El .zip se sube a addons.mozilla.org para que Mozilla lo firme ("distribuir por mi cuenta").
# El .xpi firmado que devuelve se publica en la versión de GitHub con el nombre QuietRadianes-Extension.xpi.
param([string]$Salida = (Split-Path $PSScriptRoot -Parent))
$ErrorActionPreference = 'Stop'
$origen = Join-Path (Split-Path $PSScriptRoot -Parent) 'archivos-internos\extension-chrome'
$m = Get-Content (Join-Path $origen 'manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json

$m.background = [pscustomobject]@{ scripts = @('background.js') }   # Firefox no usa service_worker
$m | Add-Member -NotePropertyName browser_specific_settings -NotePropertyValue ([pscustomobject]@{
    gecko = [pscustomobject]@{
      id = 'quietradianes-extension@quiet115.github.io'
      strict_min_version = '140.0'
      # No se envía ningún dato personal: solo se pregunta a GitHub cuál es la última versión.
      data_collection_permissions = [pscustomobject]@{ required = @('none') }
      update_url = 'https://raw.githubusercontent.com/Quiet115/QuietRadianes-Extension/main/firefox/updates.json'
    }
  })

$trabajo = Join-Path ([IO.Path]::GetTempPath()) ('firefox-' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory $trabajo | Out-Null
try {
  Copy-Item (Join-Path $origen '*') $trabajo
  [IO.File]::WriteAllText((Join-Path $trabajo 'manifest.json'), ($m | ConvertTo-Json -Depth 8), (New-Object Text.UTF8Encoding($false)))
  $zip = Join-Path $Salida "QuietRadianes-Extension-firefox-$($m.version).zip"
  if (Test-Path $zip) { Remove-Item $zip -Force }
  Compress-Archive (Join-Path $trabajo '*') $zip
  "Listo: $zip"
} finally {
  Remove-Item $trabajo -Recurse -Force
}

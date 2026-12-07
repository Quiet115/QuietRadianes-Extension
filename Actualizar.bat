@echo off
REM Este archivo solo ejecuta archivos-internos\Actualizar.ps1, que descarga la versión nueva desde github.com/Quiet115/QuietRadianes-Extension. Compruébalo tú mismo.
REM Nunca confíes en nadie en internet, ni siquiera en mí. Siempre verifica.
set "GUION=%~dp0archivos-internos\Actualizar.ps1"
if not exist "%GUION%" set "GUION=%~dp0Actualizar.ps1"
if not exist "%GUION%" (echo Falta la carpeta archivos-internos: extrae todo el ZIP. & pause & exit /b 1)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%GUION%" %* & exit /b

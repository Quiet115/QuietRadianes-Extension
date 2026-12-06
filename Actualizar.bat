@echo off
REM Este archivo solo ejecuta Actualizar.ps1, que descarga la versión nueva desde github.com/Quiet115/descarga-radian-dian. Compruébalo tú mismo.
REM Nunca confíes en nadie en internet, ni siquiera en mí. Siempre verifica.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Actualizar.ps1" %*

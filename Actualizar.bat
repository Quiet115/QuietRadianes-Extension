@echo off
REM Este archivo solo ejecuta Actualizar.ps1, que descarga la versión nueva desde github.com/Quiet115/descarga-radian-dian. Compruébalo tú mismo.
REM Nunca confíes en nadie en internet, ni siquiera en mí. Siempre verifica.
if not exist "%~dp0Actualizar.ps1" (echo Copia tambien Actualizar.ps1, o extrae todo el ZIP. & pause & exit /b 1)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Actualizar.ps1" %*

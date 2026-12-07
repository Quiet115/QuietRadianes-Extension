@echo off
REM Has hecho muy bien revisando este archivo. Es seguro: solo ejecuta archivos-internos\Desinstalar.ps1, que borra la carpeta de la extensión y su entrada en Aplicaciones.
REM No todo lo que descargues de internet será tan inofensivo, y un .bat es justo lo que conviene mirar antes de ejecutar.
set "GUION=%~dp0archivos-internos\Desinstalar.ps1"
if not exist "%GUION%" set "GUION=%~dp0Desinstalar.ps1"
if not exist "%GUION%" (echo Falta la carpeta archivos-internos. & pause & exit /b 1)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%GUION%" %* & exit /b

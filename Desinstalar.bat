@echo off
REM Has hecho muy bien revisando este archivo. Es seguro: solo ejecuta Desinstalar.ps1, que borra la carpeta de la extensión y su entrada en Aplicaciones.
REM No todo lo que descargues de internet será tan inofensivo, y un .bat es justo lo que conviene mirar antes de ejecutar.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Desinstalar.ps1" %*

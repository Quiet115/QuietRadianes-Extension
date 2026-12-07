@echo off
REM Gracias por desconfiar y abrir este archivo. Es seguro: solo ejecuta Instalar.ps1, que también puedes leer.
REM Cada uno de los tres .bat de este proyecto trae un mensaje distinto, y este es el primero.
if not exist "%~dp0Instalar.ps1" (echo Primero extrae todo el ZIP: clic derecho, "Extraer todo". & pause & exit /b 1)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Instalar.ps1" %*

@echo off
REM Gracias por desconfiar y abrir este archivo. Es seguro: solo ejecuta archivos-internos\Instalar.ps1, que también puedes leer.
REM Cada uno de los tres .bat de este proyecto trae un mensaje distinto, y este es el primero.
set "GUION=%~dp0archivos-internos\Instalar.ps1"
if not exist "%GUION%" set "GUION=%~dp0Instalar.ps1"
if not exist "%GUION%" (echo Primero extrae todo el ZIP: clic derecho, "Extraer todo". & pause & exit /b 1)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%GUION%" %* & exit /b

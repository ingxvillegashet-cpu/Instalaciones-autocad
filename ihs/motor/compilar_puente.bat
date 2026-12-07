@echo off
chcp 65001 >nul
title Compilando puente IHS - Instalaciones NTC
cd /d "%~dp0"
echo.
echo  === Puente AutoCAD (IHS) - Instalaciones NTC: generando ihs_puente.exe ===
echo.
set "PY="
py -3 -c "import sys" >nul 2>nul && set "PY=py -3"
if not defined PY (
  python -c "import sys" >nul 2>nul && set "PY=python"
)
if not defined PY (
  echo  No se encontro Python. Instale Python 3.10+ desde python.org marcando "Add python.exe to PATH".
  start "" "https://www.python.org/downloads/"
  pause
  exit /b 1
)
%PY% -m pip install -r requirements.txt
%PY% -m PyInstaller --noconfirm --clean --onefile --noconsole ^
  --name "ihs_puente" ^
  --collect-data docx ^
  ihs_puente.py
echo.
if exist "dist\ihs_puente.exe" (
  echo  Listo: dist\ihs_puente.exe
  echo  En AutoCAD ejecute IHSMOTOR y elija ese archivo.
  explorer dist
) else (
  echo  La compilacion fallo. Revise los mensajes de arriba.
)
pause

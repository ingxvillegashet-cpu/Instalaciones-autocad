@echo off
chcp 65001 >nul
title Compilando Instalaciones NTC
cd /d "%~dp0"
echo.
echo  === Instalaciones NTC: generando el ejecutable ===
echo.

rem --- Buscar un Python real (no el acceso directo de Microsoft Store) ---
set "PY="
py -3 -c "import sys" >nul 2>nul && set "PY=py -3"
if not defined PY (
  python -c "import sys" >nul 2>nul && set "PY=python"
)
if not defined PY (
  for /d %%D in ("%LocalAppData%\Programs\Python\Python3*") do (
    if exist "%%D\python.exe" set "PY="%%D\python.exe""
  )
)
if not defined PY (
  for /d %%D in ("%ProgramFiles%\Python3*") do (
    if exist "%%D\python.exe" set "PY="%%D\python.exe""
  )
)
if not defined PY (
  echo  No se encontro Python instalado en esta computadora.
  echo.
  echo  1. Descargue Python 3.12 desde https://www.python.org/downloads/
  echo  2. Al instalar, marque la casilla "Add python.exe to PATH".
  echo  3. Vuelva a ejecutar este archivo.
  echo.
  start "" "https://www.python.org/downloads/"
  pause
  exit /b 1
)

echo  Usando: %PY%
%PY% --version
echo.
%PY% -m pip install --upgrade pip
%PY% -m pip install -r requirements.txt
if errorlevel 1 (
  echo.
  echo  No se pudieron instalar las librerias. Revise su conexion a internet.
  pause
  exit /b 1
)
%PY% -m PyInstaller --noconfirm --clean --onefile --windowed ^
  --name "InstalacionesNTC" ^
  --icon "icono.ico" ^
  --add-data "icono.ico;." ^
  --collect-all customtkinter ^
  --collect-data docx ^
  --collect-all pymupdf ^
  --hidden-import fitz ^
  app.py
echo.
if exist "dist\InstalacionesNTC.exe" (
  echo  Listo: dist\InstalacionesNTC.exe
  explorer dist
) else (
  echo  La compilacion fallo. Revise los mensajes de arriba.
)
pause

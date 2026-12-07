@echo off
chcp 65001 >nul
cd /d "%~dp0"
title Instalar MCP de AutoCAD
echo  Cierre la app de Claude por completo antes de continuar ^(clic derecho en su icono junto al reloj, Salir^).
pause
set "PY="
py -3 -c "import sys" >nul 2>nul && set "PY=py -3"
if not defined PY python -c "import sys" >nul 2>nul && set "PY=python"
if not defined PY (
  echo  No se encontro Python. Instalelo de python.org ^(marque "Add to PATH"^) y vuelva a correr esto.
  pause
  exit /b 1
)
echo  Instalando dependencias ^(mcp, pywin32^)...
%PY% -m pip install -q -r requirements.txt
if errorlevel 1 (
  echo  ERROR al instalar dependencias.
  pause
  exit /b 1
)
%PY% configurar_claude.py
pause

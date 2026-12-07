@echo off
cd /d "%~dp0"
set "PY="
py -3 -c "import sys" >nul 2>nul && set "PY=py -3"
if not defined PY python -c "import sys" >nul 2>nul && set "PY=python"
if not defined PY (
  echo No se encontro Python. Instale Python 3.12 desde https://www.python.org/downloads/
  pause
  exit /b 1
)
%PY% -m pip install customtkinter python-docx pillow pymupdf
%PY% app.py

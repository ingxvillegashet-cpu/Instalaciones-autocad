@echo off
rem Prueba el puente sin compilar (requiere Python con python-docx instalado).
cd /d "%~dp0"
python ihs_puente.py "%~1" "%~dp0salida_prueba.txt" "%~dp0memoria_prueba.docx" "%~dp0prueba.hidro"
type "%~dp0salida_prueba.txt"
pause

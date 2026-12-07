@echo off
chcp 65001 >nul
setlocal EnableExtensions
title Instalar IHS Instalaciones
cd /d "%~dp0"
set "B=%APPDATA%\Autodesk\ApplicationPlugins\IHS.bundle"
set "C=%B%\Contents"
echo.
echo  === IHS Instalaciones v2.2.0: instalacion ===
echo.
echo  Cierre AutoCAD antes de continuar.
pause

rem --- 1. Ejecutables: si no vienen ya compilados (ni estan de una instalacion anterior), compilarlos con Python ---
rem     El motor se recompila cuando cambia su version (motor\motor_version.txt).
set "VER=0"
if exist "motor\motor_version.txt" set /p VER=<"motor\motor_version.txt"
set "VL="
if exist "motor\dist\motor_version.txt" set /p VL=<"motor\dist\motor_version.txt"
set "VB="
if exist "%C%\motor\dist\motor_version.txt" set /p VB=<"%C%\motor\dist\motor_version.txt"
set "FALTA=1"
if "%VL%"=="%VER%" if exist "motor\dist\ihs_puente.exe" if exist "motor\dist\InstalacionesNTC.exe" set "FALTA="
if "%VB%"=="%VER%" if exist "%C%\motor\dist\ihs_puente.exe" if exist "%C%\motor\dist\InstalacionesNTC.exe" set "FALTA="
if defined FALTA (
  set "PY="
  py -3 -c "import sys" >nul 2>nul && set "PY=py -3"
  if not defined PY python -c "import sys" >nul 2>nul && set "PY=python"
)
if defined FALTA if defined PY (
  echo  Compilando el motor de calculo %VER% con %PY% ^(tarda unos minutos^)...
  pushd motor
  del /q "dist\ihs_puente.exe" "dist\InstalacionesNTC.exe" >nul 2>nul
  %PY% -m pip install -q -r requirements.txt
  if not exist "dist\ihs_puente.exe" %PY% -m PyInstaller --noconfirm --clean --onefile --noconsole --name "ihs_puente" --collect-data docx ihs_puente.py
  if not exist "dist\InstalacionesNTC.exe" %PY% -m PyInstaller --noconfirm --clean --onefile --windowed --name "InstalacionesNTC" --icon "icono.ico" --add-data "icono.ico;." --collect-all customtkinter --collect-data docx --collect-all pymupdf --hidden-import fitz app.py
  if exist "dist\ihs_puente.exe" if exist "dist\InstalacionesNTC.exe" (>"dist\motor_version.txt" echo %VER%)
  popd
)
if defined FALTA if not defined PY (
  echo  AVISO: no vienen los .exe del motor %VER% y esta PC no tiene Python.
  echo  IHS se instala igual; para calcular copie despues ihs_puente.exe e
  echo  InstalacionesNTC.exe en: %C%\motor\dist
  echo.
)

rem --- 2. Copiar al bundle de AutoCAD (carpeta de confianza, carga automatica) ---
echo  Copiando a %B% ...
mkdir "%C%\motor" >nul 2>nul
copy /y "instalador\PackageContents.xml" "%B%\" >nul
copy /y "IHS.lsp" "%C%\" >nul
copy /y "IHS_AutoCAD2017-2020.lsp" "%C%\" >nul
copy /y "LEEME.pdf" "%C%\" >nul 2>nul
copy /y "CAMBIOS.pdf" "%C%\" >nul 2>nul
robocopy "motor" "%C%\motor" /E /XD __pycache__ build /XF *.spec /NFL /NDL /NJH /NJS /NP >nul
if exist "detalles" robocopy "detalles" "%C%\detalles" /E /NFL /NDL /NJH /NJS /NP >nul
if not exist "%C%\IHS.lsp" (
  echo  ERROR: no se pudo copiar IHS.lsp. Revise permisos.
  pause
  exit /b 1
)

rem --- 3. Accesos directos y archivos .hidro ---
set "NTC=%C%\motor\dist\InstalacionesNTC.exe"
if exist "%NTC%" (
  powershell -NoProfile -ExecutionPolicy Bypass -Command ^
    "$s=New-Object -ComObject WScript.Shell;" ^
    "foreach($d in @([Environment]::GetFolderPath('Desktop'),[Environment]::GetFolderPath('Programs'))){" ^
    "$l=$s.CreateShortcut((Join-Path $d 'Instalaciones NTC.lnk'));$l.TargetPath='%NTC%';" ^
    "$l.WorkingDirectory='%C%\motor\dist';$l.IconLocation='%NTC%,0';$l.Save()}"
  reg add "HKCU\Software\Classes\.hidro" /ve /d "InstalacionesNTC.hidro" /f >nul
  reg add "HKCU\Software\Classes\InstalacionesNTC.hidro" /ve /d "Proyecto de Instalaciones NTC" /f >nul
  reg add "HKCU\Software\Classes\InstalacionesNTC.hidro\DefaultIcon" /ve /d "\"%NTC%\",0" /f >nul
  reg add "HKCU\Software\Classes\InstalacionesNTC.hidro\shell\open\command" /ve /d "\"%NTC%\" \"%%1\"" /f >nul
  echo  Accesos directos de Instalaciones NTC en el Escritorio y el menu Inicio; los .hidro abren con doble clic.
)

rem --- 4. El motor del bundle queda como el de IHS (si habia otro elegido con IHSMOTOR) ---
if exist "%C%\motor\dist\ihs_puente.exe" (
  reg add "HKCU\Software\IHS_Instalaciones" /v MOTOR /d "%C%\motor\dist\ihs_puente.exe" /f >nul
  reg add "HKCU\Software\IHS_Instalaciones" /v NTCEXE /d "%NTC%" /f >nul
)

rem --- 5. Carpeta del bundle como ubicacion de confianza (TRUSTEDPATHS) en los perfiles de AutoCAD ---
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$p='%B%\...';" ^
  "Get-ChildItem 'HKCU:\Software\Autodesk\AutoCAD' -Recurse -ErrorAction SilentlyContinue |" ^
  "Where-Object { $_.PSChildName -eq 'Variables' -and $_.PSParentPath -match 'Profiles' } |" ^
  "ForEach-Object { $t=[string](Get-ItemProperty $_.PSPath -Name TRUSTEDPATHS -ErrorAction SilentlyContinue).TRUSTEDPATHS;" ^
  "if($t -notlike ('*'+$p+'*')){ Set-ItemProperty $_.PSPath -Name TRUSTEDPATHS -Value (($t.TrimEnd(';')+';'+$p).TrimStart(';')) } }"
echo  Carpeta de IHS agregada a las ubicaciones de confianza de AutoCAD.
echo  Si aun asi AutoCAD pregunta por IHS.lsp, elija "Cargar siempre" ^(Always Load^).

echo.
echo  Listo. Abra AutoCAD: IHS se carga solo en cada dibujo y crea su menu.
echo  Si antes cargaba IHS con APPLOAD o el conjunto de inicio, quitelo de ahi
echo  para que no se cargue dos veces.
echo.
pause

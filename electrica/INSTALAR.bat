@echo off
chcp 65001 >nul
setlocal EnableExtensions
title Instalar IEL Electricas
cd /d "%~dp0"
set "B=%APPDATA%\Autodesk\ApplicationPlugins\IEL.bundle"
set "C=%B%\Contents"
echo.
echo  === IEL Electricas v0.2.0: instalacion ===
echo.
echo  Cierre AutoCAD antes de continuar.
pause

echo  Copiando a %B% ...
mkdir "%C%\biblioteca" >nul 2>nul
copy /y "instalador\PackageContents.xml" "%B%\" >nul
copy /y "IEL.lsp" "%C%\" >nul
copy /y "IEL_AutoCAD2017-2020.lsp" "%C%\" >nul
copy /y "LEEME.md" "%C%\" >nul 2>nul
rem La biblioteca: si ya existe el DWG (preparado en una instalacion anterior) se conserva
copy /y "biblioteca\IEL-Simbolos.dxf" "%C%\biblioteca\" >nul
if exist "biblioteca\IEL-Simbolos.dwg" copy /y "biblioteca\IEL-Simbolos.dwg" "%C%\biblioteca\" >nul
if not exist "%C%\IEL.lsp" (
  echo  ERROR: no se pudo copiar IEL.lsp. Revise permisos.
  pause
  exit /b 1
)

rem Carpeta del bundle como ubicacion de confianza (TRUSTEDPATHS) en los perfiles de AutoCAD
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$p='%B%\...';" ^
  "Get-ChildItem 'HKCU:\Software\Autodesk\AutoCAD' -Recurse -ErrorAction SilentlyContinue |" ^
  "Where-Object { $_.PSChildName -eq 'Variables' -and $_.PSParentPath -match 'Profiles' } |" ^
  "ForEach-Object { $t=[string](Get-ItemProperty $_.PSPath -Name TRUSTEDPATHS -ErrorAction SilentlyContinue).TRUSTEDPATHS;" ^
  "if($t -notlike ('*'+$p+'*')){ Set-ItemProperty $_.PSPath -Name TRUSTEDPATHS -Value (($t.TrimEnd(';')+';'+$p).TrimStart(';')) } }"
echo  Carpeta de IEL agregada a las ubicaciones de confianza de AutoCAD.

echo.
echo  Listo. Abra AutoCAD: IEL se carga solo en cada dibujo y crea el menu "IEL Electricas".
echo  Escriba IEL para el menu principal. IHS sigue funcionando igual: son independientes.
echo.
pause

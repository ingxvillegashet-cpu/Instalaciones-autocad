@echo off
chcp 65001 >nul
title Desinstalar IHS Instalaciones
set "B=%APPDATA%\Autodesk\ApplicationPlugins\IHS.bundle"
echo.
echo  Se quitara IHS de: %B%
echo  Cierre AutoCAD antes de continuar.
pause
if exist "%B%" rmdir /s /q "%B%"
del /q "%USERPROFILE%\Desktop\Instalaciones NTC.lnk" >nul 2>nul
powershell -NoProfile -Command "Remove-Item -ErrorAction SilentlyContinue (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Instalaciones NTC.lnk'),(Join-Path ([Environment]::GetFolderPath('Programs')) 'Instalaciones NTC.lnk')"
reg delete "HKCU\Software\Classes\.hidro" /f >nul 2>nul
reg delete "HKCU\Software\Classes\InstalacionesNTC.hidro" /f >nul 2>nul
reg delete "HKCU\Software\IHS_Instalaciones" /v MOTOR /f >nul 2>nul
reg delete "HKCU\Software\IHS_Instalaciones" /v NTCEXE /f >nul 2>nul
echo.
echo  IHS desinstalado. Sus opciones (biblioteca de bloques, solapa) siguen en el registro
echo  por si lo vuelve a instalar. Sus dibujos no se tocan.
echo.
pause

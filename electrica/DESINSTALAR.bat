@echo off
chcp 65001 >nul
title Desinstalar IEL Electricas
set "B=%APPDATA%\Autodesk\ApplicationPlugins\IEL.bundle"
echo  Cierre AutoCAD antes de continuar.
pause
if exist "%B%" rmdir /s /q "%B%"
reg delete "HKCU\Software\IEL_Instalaciones" /f >nul 2>nul
echo  IEL desinstalado. El menu "IEL Electricas" desaparece al reiniciar AutoCAD.
pause

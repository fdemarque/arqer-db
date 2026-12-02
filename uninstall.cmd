@echo off
rem Remove o Arqer DB do Windows (veja windows\uninstall.ps1). Opcoes: -RemoveData -InstallDir pasta
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0windows\uninstall.ps1" %*
exit /b %ERRORLEVEL%

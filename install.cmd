@echo off
rem Instala o Arqer DB no Windows (veja windows\install.ps1). Opcoes: -NoPath -NoShortcut -InstallDir pasta
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0windows\install.ps1" %*
exit /b %ERRORLEVEL%

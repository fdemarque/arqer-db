@echo off
rem arqer - Arqer DB, cliente MySQL leve (versao Windows). Veja windows\arqer.py.
if not exist "%~dp0..\venv\Scripts\python.exe" (
  echo Arqer DB: instalacao incompleta ^(falta o Python da instalacao^). Rode o install.cmd de novo. 1>&2
  exit /b 1
)
"%~dp0..\venv\Scripts\python.exe" -I "%~dp0..\app\arqer.py" %*

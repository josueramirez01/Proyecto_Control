@echo off
set "puertaPython=%USERPROFILE%\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe"
if exist "%puertaPython%" (
  "%puertaPython%" "%~dp0abrir.py"
) else (
  py -3 "%~dp0abrir.py"
)
pause

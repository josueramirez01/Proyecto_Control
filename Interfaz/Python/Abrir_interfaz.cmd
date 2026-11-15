@echo off
set "puertaPython=%USERPROFILE%\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\pythonw.exe"
start "" "%puertaPython%" "%~dp0puerta.py"

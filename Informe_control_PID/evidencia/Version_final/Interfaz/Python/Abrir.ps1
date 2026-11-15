$python = Join-Path $env:USERPROFILE '.cache/codex-runtimes/codex-primary-runtime/dependencies/python/pythonw.exe'
Start-Process -FilePath $python -ArgumentList ('"' + (Join-Path $PSScriptRoot 'puerta.py') + '"') -WorkingDirectory $PSScriptRoot -WindowStyle Hidden

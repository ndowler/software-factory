@echo off
rem factory for PowerShell and cmd: runs bin/factory in Git Bash (not WSL's bash).
setlocal
set "FACTORY_BASH=%ProgramFiles%\Git\bin\bash.exe"
if not exist "%FACTORY_BASH%" set "FACTORY_BASH=%LocalAppData%\Programs\Git\bin\bash.exe"
if not exist "%FACTORY_BASH%" (echo factory: Git for Windows not found; install it from https://git-scm.com 1>&2 & exit /b 2)
"%FACTORY_BASH%" "%~dp0factory" %*

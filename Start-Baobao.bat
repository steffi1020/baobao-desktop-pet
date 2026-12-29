@echo off
setlocal
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -STA -WindowStyle Hidden -ExecutionPolicy RemoteSigned -File "%~dp0Baobao.ps1" %*
if errorlevel 1 (
  echo Baobao could not start. See README.txt for help.
  pause
)

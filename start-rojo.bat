@echo off
chcp 65001 >nul
cd /d "%~dp0"
if not exist rojo.exe (
  echo Rojo 다운로드 중...
  powershell -NoProfile -ExecutionPolicy Bypass -Command "Invoke-WebRequest -Uri 'https://github.com/rojo-rbx/rojo/releases/download/v7.6.1/rojo-7.6.1-windows-x86_64.zip' -OutFile 'rojo.zip'; Expand-Archive -Force 'rojo.zip' '.'; Remove-Item 'rojo.zip'"
)
if not exist rojo.exe (
  echo Rojo 다운로드에 실패했어요. 인터넷 연결을 확인해 주세요.
  pause
  exit /b 1
)
echo.
echo Rojo 실행 중입니다. 이 창은 닫지 마세요.
echo Studio에서 Plugins - Rojo - Connect 를 누르세요.
echo.
rojo.exe serve
pause

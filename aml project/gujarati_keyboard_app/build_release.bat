@echo off
setlocal

cd /d "%~dp0"

echo Stopping Gradle daemons...
call ".\android\gradlew.bat" --stop >nul 2>&1

echo Releasing potential file locks...
taskkill /F /IM java.exe /T >nul 2>&1
taskkill /F /IM dart.exe /T >nul 2>&1
taskkill /F /IM dartvm.exe /T >nul 2>&1

if exist ".\build\app\intermediates\lint-cache" (
    echo Removing stale lint cache...
    rmdir /s /q ".\build\app\intermediates\lint-cache" >nul 2>&1
)

echo Building release APK...
call flutter build apk %*

if errorlevel 1 (
    echo First build attempt failed. Cleaning lint cache and retrying once...
    call ".\android\gradlew.bat" --stop >nul 2>&1
    if exist ".\build\app\intermediates\lint-cache" (
        rmdir /s /q ".\build\app\intermediates\lint-cache" >nul 2>&1
    )
    call flutter build apk %*
    if errorlevel 1 (
        echo Build failed with exit code %ERRORLEVEL%.
        exit /b %ERRORLEVEL%
    )
)

echo Build succeeded: build\app\outputs\flutter-apk\app-release.apk
exit /b 0
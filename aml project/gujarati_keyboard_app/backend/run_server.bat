@echo off
echo Starting api_server.py...
python api_server.py > server_log.txt 2>&1
if int %ERRORLEVEL% neq 0 (
    echo Server failed with exit code %ERRORLEVEL%
)

@echo off
chcp 65001 >nul
setlocal
echo [INFO] renamed to "xin-huan-jing-yi-jian-zhuang-hao.cmd" (auto-forwarding)...
call "%~dp0新环境一键装好.cmd" %*
exit /b %ERRORLEVEL%

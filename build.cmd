@echo off
setlocal
call "%~dp0_zig.cmd" || exit /b 1
pushd "%~dp0"
"%ZIG%" build %*
set "result=%errorlevel%"
popd
exit /b %result%

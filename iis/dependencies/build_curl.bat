@echo off
setlocal
set "curl_archive=%SOURCE_DIR%\%CURL%"
set "curl_source=%WORK_DIR%\%CURL:~0,-4%"
set "curl_build=%WORK_DIR%\curl-build"
set "curl_install=%WORK_DIR%\curl"

if not exist "%curl_archive%" (
    echo File not found: "%curl_archive%"
    exit /B 1
)

powershell.exe -NoProfile -NonInteractive -Command "if ((Get-FileHash -LiteralPath $env:curl_archive -Algorithm SHA256 -ErrorAction Stop).Hash -ne $env:CURL_SHA256) { exit 1 }"
if errorlevel 1 (
    echo SHA-256 verification failed for "%curl_archive%".
    exit /B 1
)

7z.exe x -y "-o%WORK_DIR%" "%curl_archive%"
if errorlevel 1 goto build_failed

rem NMake uses the x86 or x64 MSVC environment set by build_dependencies.bat.
"%CMAKE_DIR%\cmake.exe" -S "%curl_source%" -B "%curl_build%" -G "NMake Makefiles" ^
    -DCMAKE_BUILD_TYPE=Release "-DCMAKE_INSTALL_PREFIX=%curl_install%" ^
    -DCMAKE_INSTALL_BINDIR=bin -DCMAKE_INSTALL_LIBDIR=lib ^
    -DBUILD_SHARED_LIBS=ON -DBUILD_STATIC_LIBS=OFF -DIMPORT_LIB_SUFFIX= ^
    -DBUILD_CURL_EXE=OFF -DBUILD_TESTING=OFF -DBUILD_EXAMPLES=OFF ^
    -DBUILD_LIBCURL_DOCS=OFF -DBUILD_MISC_DOCS=OFF ^
    -DCURL_USE_SCHANNEL=ON -DUSE_WIN32_IDN=ON -DCURL_ZLIB=ON ^
    "-DZLIB_INCLUDE_DIR=%WORK_DIR%\zlib" "-DZLIB_LIBRARY=%WORK_DIR%\zlib\zdll.lib" ^
    -DCURL_USE_LIBPSL=OFF -DCURL_USE_LIBSSH2=OFF -DUSE_NGHTTP2=OFF ^
    -DCURL_BROTLI=OFF -DCURL_ZSTD=OFF
if errorlevel 1 goto build_failed

"%CMAKE_DIR%\cmake.exe" --build "%curl_build%" --target install
if errorlevel 1 goto build_failed

copy /Y "%curl_install%\bin\libcurl.dll" "%OUTPUT_DIR%\libcurl.dll"
if errorlevel 1 goto build_failed
copy /Y "%curl_install%\lib\libcurl.lib" "%OUTPUT_DIR%\libcurl.lib"
if errorlevel 1 goto build_failed
copy /Y "%curl_install%\lib\libcurl.lib" "%curl_install%\libcurl.lib"
if errorlevel 1 goto build_failed
exit /B 0

:build_failed
echo Failed to build %CURL%.
exit /B 1

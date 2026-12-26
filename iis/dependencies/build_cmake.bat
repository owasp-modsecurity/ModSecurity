@cd "%WORK_DIR%"

@if NOT EXIST "%SOURCE_DIR%\%CMAKE%" goto file_not_found

@powershell.exe -NoProfile -NonInteractive -Command "$archive = Join-Path $env:SOURCE_DIR $env:CMAKE; if ((Get-FileHash -LiteralPath $archive -Algorithm SHA256 -ErrorAction Stop).Hash -ne $env:CMAKE_SHA256) { exit 1 }"
@if errorlevel 1 goto invalid_archive

@7z.exe x "%SOURCE_DIR%\%CMAKE%"
@if NOT (%ERRORLEVEL%) == (0) goto something_went_wrong

@exit /B 0

:file_not_found
@echo File not found: %SOURCE_DIR%\%CMAKE%
@goto failed

:something_went_wrong
@echo Something went wrong while unzip CMake files.
@goto failed

:invalid_archive
@echo SHA-256 verification failed for "%SOURCE_DIR%\%CMAKE%".
@goto failed

:failed
@exit /B 1

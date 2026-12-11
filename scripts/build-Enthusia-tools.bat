@echo off
setlocal EnableExtensions EnableDelayedExpansion

REM ============================================================
REM  CONFIG  --  edit ONLY this block to relocate anything
REM ============================================================
set "PS2RECOMP_DIR=%~dp0..\tools\PS2Recomp"
set "LLVM_MINGW_DIR=%~dp0..\tools\llvm-mingw"
set "EXES_OUT=%~dp0..\tools\ps2recompExes"
set "BUILD_JOBS=4"
REM ============================================================

REM Normalize to absolute paths
for %%I in ("%PS2RECOMP_DIR%")  do set "PS2RECOMP_DIR=%%~fI"
for %%I in ("%LLVM_MINGW_DIR%") do set "LLVM_MINGW_DIR=%%~fI"
for %%I in ("%EXES_OUT%")       do set "EXES_OUT=%%~fI"
for %%I in ("%~dp0..")          do set "PROJECT_DIR=%%~fI"

set "BUILD_DIR=%PS2RECOMP_DIR%\out\build"
set "LOG_DIR=%PROJECT_DIR%\logs"
set "LOG=%LOG_DIR%\ps2recomp_build.log"

REM ---- Args ----
:args
if "%~1"=="" goto :go
if /i "%~1"=="--clean" ( set "CLEAN=1" & shift & goto :args )
if /i "%~1"=="--jobs"  ( set "BUILD_JOBS=%~2" & shift & shift & goto :args )
if /i "%~1"=="-h"      goto :usage
if /i "%~1"=="--help"  goto :usage
echo [ERR] Unknown arg: %~1
exit /b 1
:usage
echo Usage: %~nx0 [--clean] [--jobs N]
echo.
echo   --clean     wipe build dir AND %EXES_OUT% before configuring
echo   --jobs N    parallel compile jobs (default 4)
echo.
echo Edit the CONFIG block at the top to change paths.
exit /b 0

:go
echo [..] PS2Recomp    : %PS2RECOMP_DIR%
echo [..] Build dir     : %BUILD_DIR%
echo [..] Output exes   : %EXES_OUT%
echo [..] Jobs          : %BUILD_JOBS%
echo [..] Log           : %LOG%
echo.

if not exist "%PS2RECOMP_DIR%\CMakeLists.txt" (
    echo [ERR] Missing: %PS2RECOMP_DIR%\CMakeLists.txt
    exit /b 1
)
if not exist "%LOG_DIR%" mkdir "%LOG_DIR%"
del /q "%LOG%" 2>nul

REM ---- Optional clean ----
if "%CLEAN%"=="1" (
    echo [..] --clean: removing %BUILD_DIR%
    if exist "%BUILD_DIR%" rmdir /s /q "%BUILD_DIR%"
    echo [..] --clean: removing %EXES_OUT%
    if exist "%EXES_OUT%" rmdir /s /q "%EXES_OUT%"
)

REM ---- Toolchain ----
set "TC_ARGS="
if exist "%LLVM_MINGW_DIR%\bin\x86_64-w64-mingw32-clang++.exe" (
    set "PATH=%LLVM_MINGW_DIR%\bin;!PATH!"
    set "TC_ARGS=-DCMAKE_C_COMPILER=!LLVM_MINGW_DIR!\bin\x86_64-w64-mingw32-clang.exe -DCMAKE_CXX_COMPILER=!LLVM_MINGW_DIR!\bin\x86_64-w64-mingw32-clang++.exe"
    echo [..] Toolchain    : llvm-mingw
) else (
    echo [..] Toolchain    : auto-detect
)

REM ---- Stale-cache guard (moved checkout) ----
if exist "%BUILD_DIR%\CMakeCache.txt" (
    set "FWD=!PS2RECOMP_DIR:\=/!"
    findstr /c:"CMAKE_HOME_DIRECTORY:INTERNAL=!FWD!" "%BUILD_DIR%\CMakeCache.txt" >nul 2>&1
    if errorlevel 1 (
        echo [..] Stale cache detected - wiping %BUILD_DIR%
        rmdir /s /q "%BUILD_DIR%"
    )
)

REM ---- CMake generator: prefer Ninja, fall back to MinGW Makefiles ----
REM No generator install is strictly required: any ninja on PATH works
REM (msys2/mingw, esp-idf, winget, pip install ninja). Without ninja,
REM mingw32-make (ships with msys2/mingw-w64) is used instead.
set "GEN_ARGS=-G Ninja"
where ninja >nul 2>&1
if errorlevel 1 (
    where mingw32-make >nul 2>&1
    if not errorlevel 1 (
        set "GEN_ARGS=-G MinGW Makefiles"
    ) else (
        echo [ERR] No CMake generator found. Install ninja ^(e.g. winget install Ninja-build.Ninja or pip install ninja^) or mingw32-make.
        exit /b 1
    )
)
echo [..] Generator    : !GEN_ARGS!

REM ---- Configure ----
echo [..] Configuring...
cmake -S "%PS2RECOMP_DIR%" -B "%BUILD_DIR%" !GEN_ARGS! ^
      -DCMAKE_BUILD_TYPE=Release ^
      -DCMAKE_DISABLE_PRECOMPILE_HEADERS=ON ^
      -DPS2X_ENABLE_LTO=OFF ^
      %TC_ARGS% >>"%LOG%" 2>&1 <nul
if errorlevel 1 (
    echo [ERR] Configure failed - see %LOG%
    exit /b 1
)
echo [..] Configure OK

REM ---- Build ----
echo [..] Building...
cmake --build "%BUILD_DIR%" --target ps2_analyzer ps2_recomp --parallel %BUILD_JOBS% >>"%LOG%" 2>&1 <nul
if errorlevel 1 (
    echo [..] Retrying with ps2x* target names...
    cmake --build "%BUILD_DIR%" --target ps2xAnalyzer ps2xRecomp --parallel %BUILD_JOBS% >>"%LOG%" 2>&1 <nul
    if errorlevel 1 (
        echo [ERR] Build failed - see %LOG%
        exit /b 1
    )
)
echo [..] Build OK

REM ---- Locate built exes ----
set "FOUND_A="
set "FOUND_R="
for /f "usebackq delims=" %%F in (`dir /s /b "%BUILD_DIR%\ps2_analyzer.exe" 2^>nul ^<nul`) do set "FOUND_A=%%F"
for /f "usebackq delims=" %%F in (`dir /s /b "%BUILD_DIR%\ps2_recomp.exe"   2^>nul ^<nul`) do set "FOUND_R=%%F"
REM Fallback: wildcard search
if not defined FOUND_A for /f "usebackq delims=" %%F in (`dir /s /b "%BUILD_DIR%\*analyzer*.exe" 2^>nul ^<nul`) do set "FOUND_A=%%F"
if not defined FOUND_R for /f "usebackq delims=" %%F in (`dir /s /b "%BUILD_DIR%\*recomp*.exe"   2^>nul ^<nul`) do set "FOUND_R=%%F"

if not defined FOUND_A (
    echo [ERR] ps2_analyzer.exe not found under %BUILD_DIR%
    exit /b 1
)
if not defined FOUND_R (
    echo [ERR] ps2_recomp.exe not found under %BUILD_DIR%
    exit /b 1
)
echo   [OK] !FOUND_A!
echo   [OK] !FOUND_R!

REM ---- Smoke test: analyzer must print something OR exit non-zero ----
echo [..] Smoke-testing built analyzer...
set "SMOKE_OUT="
for /f "usebackq delims=" %%L in (`""!FOUND_A!" 2^>^&1 ^<nul"`) do set "SMOKE_OUT=1"
"!FOUND_A!" >nul 2>&1 <nul
set "SMOKE_RC=!ERRORLEVEL!"
if "!SMOKE_OUT!"=="" if "!SMOKE_RC!"=="0" (
    echo [ERR] Built analyzer prints nothing AND exits 0 - it is a STUB.
    echo [ERR] Source in %PS2RECOMP_DIR% does not produce a working tool.
    echo [ERR] Nothing to copy. Fix the source or get a working PS2Recomp.
    exit /b 1
)
echo   [OK] Analyzer responds ^(output or exit !SMOKE_RC!^)

REM ---- Copy to EXES_OUT ----
echo [..] Copying exes to %EXES_OUT% ...
if not exist "%EXES_OUT%" mkdir "%EXES_OUT%"
copy /y "!FOUND_A!" "%EXES_OUT%\" >nul
if errorlevel 1 ( echo [ERR] copy analyzer failed & exit /b 1 )
copy /y "!FOUND_R!" "%EXES_OUT%\" >nul
if errorlevel 1 ( echo [ERR] copy recompiler failed & exit /b 1 )
echo   [OK] Copied

REM ---- Copy llvm-mingw runtime DLLs (harmless if statically linked) ----
if exist "%LLVM_MINGW_DIR%\bin" (
    for %%D in (libc++.dll libc++abi.dll libunwind.dll libwinpthread-1.dll libssp-0.dll) do (
        if exist "%LLVM_MINGW_DIR%\bin\%%D" (
            copy /y "%LLVM_MINGW_DIR%\bin\%%D" "%EXES_OUT%\" >nul
            echo   [OK] Copied %%D
        )
    )
)

REM ---- Verify copied exes still run from EXES_OUT ----
echo [..] Verifying exes run from %EXES_OUT% ...
set "COPIED_A=%EXES_OUT%\ps2_analyzer.exe"
set "COPIED_R=%EXES_OUT%\ps2_recomp.exe"

set "COPY_SMOKE="
for /f "usebackq delims=" %%L in (`""!COPIED_A!" 2^>^&1 ^<nul"`) do set "COPY_SMOKE=1"
"!COPIED_A!" >nul 2>&1 <nul
set "COPY_RC=!ERRORLEVEL!"
if "!COPY_SMOKE!"=="" if "!COPY_RC!"=="0" (
    echo [ERR] Copied analyzer prints nothing AND exits 0 - missing DLLs or copy corrupted?
    echo [..] Try: set PATH=%LLVM_MINGW_DIR%\bin;%%PATH%%  then run it manually
    exit /b 1
)
echo   [OK] !COPIED_A!
echo   [OK] !COPIED_R!

REM ---- Point scripts\build.bat at the right place ----
echo.
echo [OK] Done.
echo.
echo Next: make sure scripts\build.bat's ANALYZER_TOOL and RECOMPILER_TOOL point at:
echo   %EXES_OUT%\ps2_analyzer.exe
echo   %EXES_OUT%\ps2_recomp.exe
echo (Most recent build.bat already does - if it points at PS2Recomp\out\build, update it.)
endlocal
exit /b 0
@echo off
setlocal EnableExtensions EnableDelayedExpansion

REM ============================================================
REM  Enthusia Professional Racing - Static Recompilation
REM  Windows build script (mirrors scripts/build.sh)
REM ============================================================

REM ---- Locations ----
set "SCRIPT_DIR=%~dp0"
if "%SCRIPT_DIR:~-1%"=="\" set "SCRIPT_DIR=%SCRIPT_DIR:~0,-1%"
for %%I in ("%SCRIPT_DIR%\..") do set "PROJECT_DIR=%%~fI"

REM PS2Recomp checkout (override with: set PS2RECOMP_DIR=D:\some\where)
if not defined PS2RECOMP_DIR set "PS2RECOMP_DIR=%PROJECT_DIR%\tools\PS2Recomp"
set "PS2RECOMP_BUILD_DIR=%PS2RECOMP_DIR%\out\build"

set "ELF_FILE=%PROJECT_DIR%\game\SLUS_209.67"
set "CONFIG_FILE=%PROJECT_DIR%\config\enthusia_config.toml"
set "OUTPUT_DIR=%PROJECT_DIR%\output"
set "BUILD_DIR=%PROJECT_DIR%\build"
set "RECOMPILED_DIR=%OUTPUT_DIR%\recompiled"
set "ENTRY_EXE=%BUILD_DIR%\enthusia_entry.exe"

REM PS2Recomp tool executables
set "ANALYZER_TOOL=%PROJECT_DIR%\tools\ps2recompExes\ps2_analyzer.exe"
set "RECOMPILER_TOOL=%PROJECT_DIR%\tools\ps2recompExes\ps2_recomp.exe"

REM Parallel compile jobs. Default 1 because each clang.exe compiling a
REM recompiled .cpp with heavy headers can peak at 1-3 GB. With 16 GB RAM,
REM keep this low. Raise to 2 only after a successful -j 1 build.
if not defined BUILD_JOBS set "BUILD_JOBS=1"

REM Optional: prefer llvm-mingw toolchain if it's on disk
if exist "%PROJECT_DIR%\tools\llvm-mingw\bin\x86_64-w64-mingw32-clang++.exe" (
    set "PATH=%PROJECT_DIR%\tools\llvm-mingw\bin;!PATH!"
    set "CC=%PROJECT_DIR%\tools\llvm-mingw\bin\x86_64-w64-mingw32-clang.exe"
    set "CXX=%PROJECT_DIR%\tools\llvm-mingw\bin\x86_64-w64-mingw32-clang++.exe"
)

REM ---- Argument parsing ----
set "RUN_GAME=0"
:parse_args
if "%~1"=="" goto :start
if /i "%~1"=="--run"  ( set "RUN_GAME=1" & shift & goto :parse_args )
if /i "%~1"=="--help" goto :usage
if /i "%~1"=="-h"     goto :usage
echo [ERR] Unknown argument: %~1
exit /b 1

:usage
echo Usage: %~nx0 [options]
echo.
echo Options:
echo   --run    Run the game after building
echo   --help   Show this help message
echo.
echo Environment variables:
echo   BUILD_JOBS      Parallel compile jobs (default 1; raise only if RAM allows)
echo   PS2RECOMP_DIR   Path to PS2Recomp checkout (default: tools\PS2Recomp submodule)
exit /b 0

:start
echo.
echo ==================================================
echo   Enthusia Professional Racing - Static Recompilation
echo ==================================================

call :check_tools
if errorlevel 1 exit /b 1
call :check_elf
if errorlevel 1 exit /b 1
call :run_analyzer
if errorlevel 1 exit /b 1
call :run_recompiler
if errorlevel 1 exit /b 1
call :build_cmake
if errorlevel 1 exit /b 1

echo.
echo [ Summary ]
echo   [OK] Build process completed
echo   Executable: %ENTRY_EXE%
echo   Run with:   %~nx0 --run
echo.

if "%RUN_GAME%"=="1" (
    call :run_game
    if errorlevel 1 exit /b 1
)

endlocal
exit /b 0

REM ============================================================
REM :check_tools
REM ============================================================
:check_tools
echo.
echo [Checking Tools]
if not exist "%ANALYZER_TOOL%" (
    echo   [ERR] PS2 Analyzer not found: %ANALYZER_TOOL%
    echo   [..] Build PS2Recomp first: cmake --build "%PS2RECOMP_BUILD_DIR%"
    exit /b 1
)
echo   [OK] PS2 Analyzer found
if not exist "%RECOMPILER_TOOL%" (
    echo   [ERR] PS2 Recompiler not found: %RECOMPILER_TOOL%
    exit /b 1
)
echo   [OK] PS2 Recompiler found
if not exist "%CONFIG_FILE%" (
    echo   [ERR] Config file not found: %CONFIG_FILE%
    exit /b 1
)
echo   [OK] Configuration file found
exit /b 0

REM ============================================================
REM :check_elf
REM ============================================================
:check_elf
echo.
echo [Checking ELF File]
if not exist "%ELF_FILE%" (
    echo   [ERR] ELF not found: %ELF_FILE%
    echo   [..] Place the Enthusia ELF in: %PROJECT_DIR%\game\
    exit /b 1
)
echo   [OK] ELF found: %ELF_FILE%
where readelf >nul 2>&1
if not errorlevel 1 (
    echo   [..] ELF header:
    readelf -h "%ELF_FILE%" 2>nul
)
exit /b 0

REM ============================================================
REM :run_analyzer
REM ============================================================
:run_analyzer
echo.
echo [Running Analyzer]
if not exist "%OUTPUT_DIR%" mkdir "%OUTPUT_DIR%"
"%ANALYZER_TOOL%" "%ELF_FILE%" "%CONFIG_FILE%"
if errorlevel 1 (
    echo   [ERR] Analyzer failed ^(exit %errorlevel%^)
    exit /b 1
)
echo   [OK] Analyzer completed
exit /b 0

REM ============================================================
REM :run_recompiler
REM ============================================================
:run_recompiler
echo.
echo [Running Recompiler]
"%RECOMPILER_TOOL%" "%CONFIG_FILE%"
if errorlevel 1 (
    echo   [ERR] Recompiler failed ^(exit %errorlevel%^)
    exit /b 1
)
if not exist "%RECOMPILED_DIR%" (
    echo   [ERR] Recompiler produced no output: %RECOMPILED_DIR%
    exit /b 1
)
set /a COUNT=0
for /r "%RECOMPILED_DIR%" %%F in (*.cpp) do set /a COUNT+=1
echo   [OK] Recompiler completed - Generated !COUNT! C++ files
exit /b 0

REM ============================================================
REM :build_cmake
REM ============================================================
:build_cmake
echo.
echo [Building with CMake]
if not exist "%BUILD_DIR%" mkdir "%BUILD_DIR%"

REM Detect ccache; skip launcher flags if it isn't installed
set "CCACHE_FLAGS="
where ccache >nul 2>&1
if not errorlevel 1 (
    set "CCACHE_FLAGS=-DCMAKE_C_COMPILER_LAUNCHER=ccache -DCMAKE_CXX_COMPILER_LAUNCHER=ccache"
    echo   [..] ccache detected ^- enabling launcher
) else (
    echo   [..] ccache not found ^- building without it
)

REM Explicit toolchain overrides only if CC/CXX set above
set "TOOLCHAIN_FLAGS="
if defined CC  set "TOOLCHAIN_FLAGS=!TOOLCHAIN_FLAGS! -DCMAKE_C_COMPILER=!CC!"
if defined CXX set "TOOLCHAIN_FLAGS=!TOOLCHAIN_FLAGS! -DCMAKE_CXX_COMPILER=!CXX!"

REM Generator is chosen once on first configure and cached in CMakeCache.
REM Prefer ninja if on PATH, else mingw32-make (msys2/mingw-w64).
set "GEN_ARGS="
if not exist "%BUILD_DIR%\CMakeCache.txt" (
    where ninja >nul 2>&1
    if not errorlevel 1 (
        set "GEN_ARGS=-G Ninja"
    ) else (
        where mingw32-make >nul 2>&1
        if not errorlevel 1 (
            set "GEN_ARGS=-G MinGW Makefiles"
        ) else (
            echo   [ERR] No CMake generator found - install ninja ^(winget install Ninja-build.Ninja or pip install ninja^) or mingw32-make
            exit /b 1
        )
    )
    echo   [..] Generator: !GEN_ARGS!
)

echo   [..] Configuring CMake...
cmake -S "%PROJECT_DIR%" -B "%BUILD_DIR%" !GEN_ARGS! ^
      -DCMAKE_BUILD_TYPE=Release ^
      -DCMAKE_DISABLE_PRECOMPILE_HEADERS=ON ^
      !TOOLCHAIN_FLAGS! !CCACHE_FLAGS!
if errorlevel 1 (
    echo   [ERR] CMake configure failed
    exit /b 1
)

echo   [..] Building with --parallel %BUILD_JOBS% ...
cmake --build "%BUILD_DIR%" --parallel %BUILD_JOBS%
if errorlevel 1 (
    echo   [ERR] Build failed
    echo   [..] If RAM was the problem, ensure BUILD_JOBS=1 and close other apps
    exit /b 1
)

if not exist "%ENTRY_EXE%" (
    echo   [ERR] Executable not produced: %ENTRY_EXE%
    echo   [..] Check the CMake target name ^(may not be 'enthusia_entry'^)
    exit /b 1
)
echo   [OK] Build completed: %ENTRY_EXE%
exit /b 0

REM ============================================================
REM :run_game
REM ============================================================
:run_game
echo.
echo [Running Game]
if not exist "%ENTRY_EXE%" (
    echo   [ERR] Executable not found: %ENTRY_EXE%
    exit /b 1
)
pushd "%BUILD_DIR%"
"%ENTRY_EXE%"
set "RC=%ERRORLEVEL%"
popd
exit /b %RC%
exit /b %RC%
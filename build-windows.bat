@echo off
setlocal EnableExtensions

rem One-click test build for ChickenUSA/mpv-hc.
rem Prerequisites are listed below; this script does not install toolchains.

cd /d "%~dp0"
if errorlevel 1 (
    echo ERROR: Could not enter the repository directory.
    pause
    exit /b 1
)

echo.
echo ============================================================
echo  mpv-hc - Windows x64 test build
echo ============================================================
echo.

rem Locate Visual Studio Build Tools / Community with the Clang component.
set "VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
if exist "%VSWHERE%" goto :vswhere_found
echo ERROR: Visual Studio Installer / Build Tools was not found.
echo Install Visual Studio 2022 Build Tools with:
echo   - Desktop development with C++
echo   - C++ Clang tools for Windows
echo   - Windows 10 or 11 SDK
goto :fail

:vswhere_found

rem Avoid FOR /F command parsing here: the default Program Files (x86) path
rem contains parentheses, which can break the command-substitution parser.
set "VSINSTALL_FILE=%TEMP%\mpv-hc-vsinstall-%RANDOM%.txt"
"%VSWHERE%" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Llvm.Clang -property installationPath > "%VSINSTALL_FILE%"
if errorlevel 1 (
    echo ERROR: vswhere could not query the Visual Studio installation.
    del "%VSINSTALL_FILE%" >nul 2>nul
    goto :fail
)
set /p "VSINSTALL="<"%VSINSTALL_FILE%"
del "%VSINSTALL_FILE%" >nul 2>nul
if not defined VSINSTALL (
    echo ERROR: No Visual Studio installation with the Clang component was found.
    echo Modify Visual Studio Installer and add "C++ Clang tools for Windows".
    goto :fail
)

set "VSDEVCMD=%VSINSTALL%\Common7\Tools\VsDevCmd.bat"
if exist "%VSDEVCMD%" goto :vsdevcmd_found
echo ERROR: VsDevCmd.bat was not found:
echo %VSDEVCMD%
goto :fail

:vsdevcmd_found

call "%VSDEVCMD%" -arch=amd64 -host_arch=amd64
if errorlevel 1 (
    echo ERROR: Could not initialize the Visual Studio x64 build environment.
    goto :fail
)

rem The repository's build script uses PowerShell 7 features.
where pwsh >nul 2>nul || (echo ERROR: PowerShell 7 (pwsh) is required.& goto :fail)
where meson >nul 2>nul || (echo ERROR: Meson is missing from PATH.& goto :prereq)
where ninja >nul 2>nul || (echo ERROR: Ninja is missing from PATH.& goto :prereq)
where python3 >nul 2>nul || (echo ERROR: Python 3 is missing from PATH.& goto :prereq)
where git >nul 2>nul || (echo ERROR: Git is missing from PATH.& goto :prereq)
where nasm >nul 2>nul || (echo ERROR: NASM is missing from PATH.& goto :prereq)
where clang >nul 2>nul || (echo ERROR: Clang is missing from the Visual Studio environment.& goto :prereq)
where clang++ >nul 2>nul || (echo ERROR: Clang++ is missing from the Visual Studio environment.& goto :prereq)
where lld-link >nul 2>nul || (echo ERROR: lld-link is missing from the Visual Studio environment.& goto :prereq)
where llvm-rc >nul 2>nul || (echo ERROR: llvm-rc is missing from the Visual Studio environment.& goto :prereq)
where cargo >nul 2>nul || (echo ERROR: Rust/Cargo is missing from PATH.& goto :prereq)
where rustup >nul 2>nul || (echo ERROR: rustup is missing from PATH.& goto :prereq)

rustc +nightly --version >nul 2>nul
if errorlevel 1 (
    echo ERROR: Rust nightly is not installed. Run: rustup toolchain install nightly
    goto :prereq
)

set "CC=clang"
set "CXX=clang++"
set "CC_LD=lld-link"
set "CXX_LD=lld-link"
set "RUST_LD=lld-link"
set "RUSTUP_TOOLCHAIN=nightly"
set "WINDRES=llvm-rc"

rem LuaJIT's configure step needs sed from Git for Windows.
for %%I in (git.exe) do set "GIT_EXE=%%~$PATH:I"
if not defined GIT_EXE goto :skip_sed
for %%I in ("%GIT_EXE%") do if exist "%%~dpI..\usr\bin\sed.exe" set "PATH=%%~dpI..\usr\bin;%PATH%"
:skip_sed

echo.
echo All required commands were found.
echo.
echo This first build downloads and compiles mpv's dependencies and may take
echo a long time. Later builds reuse the build directory.
echo.
echo Starting ci\build-win32.ps1 ...
echo.

pwsh -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0ci\build-win32.ps1"
set "BUILD_EXIT=%ERRORLEVEL%"

if not "%BUILD_EXIT%"=="0" (
    echo.
    echo BUILD FAILED. Review the error above and build\meson-logs if present.
    pause
    exit /b %BUILD_EXIT%
)

echo.
echo ============================================================
echo  BUILD SUCCEEDED
echo ============================================================
echo.
echo Test executable: %~dp0build\mpv.exe
echo Console executable: %~dp0build\mpv.com
echo.
echo The build script also places the required Vulkan DLL and mpv batch
echo launchers in the build directory.
echo.
pause
exit /b 0

:prereq
echo.
echo Install the missing prerequisites and ensure they are on PATH:
echo   - PowerShell 7
echo   - Meson and Ninja
echo   - Python 3
echo   - Git for Windows
echo   - NASM
echo   - Rust via rustup, including the nightly toolchain
echo   - Visual Studio 2022 Build Tools: Clang, C++ tools, Windows SDK
echo.
echo The build uses Meson subprojects to fetch/build its dependencies.
echo See DOCS\compile-windows.md for background and setup details.
goto :fail

:fail
echo.
pause
exit /b 1

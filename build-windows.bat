@echo off
setlocal EnableExtensions

set "PATH=%APPDATA%\Python\Python313\Scripts;%PATH%"

rem One-click test build for ChickenUSA/mpv-hc.
cd /d "%~dp0"
if errorlevel 1 goto :bad_repo

echo.
echo ============================================================
echo  mpv-hc - Windows x64 test build
echo ============================================================
echo.

rem Locate Visual Studio Build Tools / Community with the Clang component.
set "VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
if not exist "%VSWHERE%" goto :no_vswhere

set "VSINSTALL_FILE=%TEMP%\mpv-hc-vsinstall-%RANDOM%.txt"
"%VSWHERE%" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Llvm.Clang -property installationPath > "%VSINSTALL_FILE%"
if errorlevel 1 goto :vswhere_failed
set /p "VSINSTALL="<"%VSINSTALL_FILE%"
del "%VSINSTALL_FILE%" >nul 2>nul
if not defined VSINSTALL goto :no_vsinstall

set "VSDEVCMD=%VSINSTALL%\Common7\Tools\VsDevCmd.bat"
if not exist "%VSDEVCMD%" goto :no_vsdevcmd

call "%VSDEVCMD%" -arch=amd64 -host_arch=amd64
if errorlevel 1 goto :vsdevcmd_failed

rem Check prerequisites one at a time. Avoid compound parenthesized commands:
rem paths and environment variables from Visual Studio can contain parentheses.
where pwsh >nul 2>nul
if errorlevel 1 goto :no_pwsh
where meson >nul 2>nul
if errorlevel 1 goto :no_meson
where ninja >nul 2>nul
if errorlevel 1 goto :no_ninja
where python3 >nul 2>nul
if errorlevel 1 goto :no_python
where git >nul 2>nul
if errorlevel 1 goto :no_git
where nasm >nul 2>nul
if errorlevel 1 goto :no_nasm
where clang >nul 2>nul
if errorlevel 1 goto :no_clang
where clang++ >nul 2>nul
if errorlevel 1 goto :no_clangxx
where lld-link >nul 2>nul
if errorlevel 1 goto :no_lld
where llvm-rc >nul 2>nul
if errorlevel 1 goto :no_llvmrc
where cargo >nul 2>nul
if errorlevel 1 goto :no_cargo
where rustup >nul 2>nul
if errorlevel 1 goto :no_rustup

rustc +nightly --version >nul 2>nul
if errorlevel 1 goto :no_nightly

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
echo This first build downloads and compiles dependencies and may take a long time.
echo.
echo Starting ci\build-win32.ps1 ...
echo.
pwsh -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0ci\build-win32.ps1"
if errorlevel 1 goto :build_failed

echo.
echo ============================================================
echo  BUILD SUCCEEDED
echo ============================================================
echo.
echo Test executable: %~dp0build\mpv.exe
echo Console executable: %~dp0build\mpv.com
echo.
pause
exit /b 0

:bad_repo
echo ERROR: Could not enter the repository directory.
goto :fail
:no_vswhere
echo ERROR: Visual Studio Installer / Build Tools was not found.
echo Install Visual Studio 2022 Build Tools with C++ tools, C++ Clang tools, and a Windows SDK.
goto :fail
:vswhere_failed
echo ERROR: vswhere could not query the Visual Studio installation.
del "%VSINSTALL_FILE%" >nul 2>nul
goto :fail
:no_vsinstall
echo ERROR: No Visual Studio installation with the Clang component was found.
echo Add "C++ Clang tools for Windows" in Visual Studio Installer.
goto :fail
:no_vsdevcmd
echo ERROR: VsDevCmd.bat was not found: "%VSDEVCMD%"
goto :fail
:vsdevcmd_failed
echo ERROR: Could not initialize the Visual Studio x64 build environment.
goto :fail
:no_pwsh
echo ERROR: PowerShell 7 (pwsh) is required.
goto :prereq
:no_meson
echo ERROR: Meson is missing from PATH.
goto :prereq
:no_ninja
echo ERROR: Ninja is missing from PATH.
goto :prereq
:no_python
echo ERROR: python3 is missing from PATH.
goto :prereq
:no_git
echo ERROR: Git is missing from PATH.
goto :prereq
:no_nasm
echo ERROR: NASM is missing from PATH.
goto :prereq
:no_clang
echo ERROR: Clang is missing from the Visual Studio environment.
goto :prereq
:no_clangxx
echo ERROR: Clang++ is missing from the Visual Studio environment.
goto :prereq
:no_lld
echo ERROR: lld-link is missing from the Visual Studio environment.
goto :prereq
:no_llvmrc
echo ERROR: llvm-rc is missing from the Visual Studio environment.
goto :prereq
:no_cargo
echo ERROR: Cargo is missing from PATH.
goto :prereq
:no_rustup
echo ERROR: rustup is missing from PATH.
goto :prereq
:no_nightly
echo ERROR: Rust nightly is not installed. Run: rustup toolchain install nightly
goto :prereq
:build_failed
echo.
echo BUILD FAILED. Review the error above and build\meson-logs if present.
goto :fail
:prereq
echo.
echo Install the missing prerequisites and ensure they are on PATH:
echo   - PowerShell 7
echo   - Meson and Ninja
echo   - Python 3 (with python3 command)
echo   - Git for Windows
echo   - NASM
echo   - Rust via rustup, including nightly
echo   - Visual Studio 2022 Build Tools: Clang, C++ tools, Windows SDK
echo See DOCS\compile-windows.md for details.
:fail
echo.
pause
exit /b 1

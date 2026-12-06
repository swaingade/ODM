@echo off
setlocal
cd /d "%~dp0"

if "%~1"=="" goto usage
if "%~2"=="" goto usage

where sqlplus >nul 2>&1
if errorlevel 1 (
  echo sqlplus was not found on PATH.
  echo Open a shell where Oracle sqlplus runs, then start this again.
  exit /b 1
)

echo Current folder: %CD%
echo Connect: %~1
echo Schema:  %~2
echo.
echo Each package is written to its own file:
echo   %~2\Packages\*.pks
echo   %~2\PackageBodies\*.pkb
echo.
echo Password is prompted by sqlplus and is not saved.
echo The extract only reads source. It does not compile production objects.
echo.

sqlplus -L "%~1" @gen_spool_packages.sql "%~2"
set rc=%ERRORLEVEL%
echo.
echo sqlplus exit code: %rc%
exit /b %rc%

:usage
echo Usage: sync_from_prod.bat user@connect SCHEMA
echo Example: sync_from_prod.bat odm_dba@PROD ODM_DBA
echo.
echo Run this in the git root, the folder that contains ODM_DBA.
echo Specs land in SCHEMA\Packages\NAME.pks
echo Bodies land in SCHEMA\PackageBodies\NAME.pkb
exit /b 1

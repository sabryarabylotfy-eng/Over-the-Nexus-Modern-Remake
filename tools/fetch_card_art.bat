@echo off
rem Card art for the Crash Town demo: double-click this file. Needs nothing
rem installed (Windows 10 1803 and later ship curl) and writes cardart\ beside it.
rem card_ids.txt is the demo decks; card_ids_full.txt is every card in the pool.
setlocal enabledelayedexpansion
cd /d "%~dp0"
set "DEST=%~dp0cardart"
set "LIST=%~dp0card_ids.txt"
set "URL=https://images.ygoprodeck.com/images/cards/"

echo Card art for Over the Nexus, into "%DEST%"
where curl >nul 2>&1 || (echo curl is missing. Windows 10 1803 or newer has it; on an older build run fetch_card_art.ps1.& pause& exit /b 1)
if not exist "%LIST%" (echo card_ids.txt is missing beside this file.& pause& exit /b 1)
if not exist "%DEST%" mkdir "%DEST%"

set /a fetched=0
set /a failed=0
for /f "usebackq delims=" %%I in ("%LIST%") do (
  set "ID=%%I"
  if not "!ID!"=="" if not exist "%DEST%\!ID!.jpg" (
    curl -f -s -L -A "over-the-nexus-local-card-art" -o "%DEST%\!ID!.jpg" "%URL%!ID!.jpg"
    if errorlevel 1 (
      del "%DEST%\!ID!.jpg" >nul 2>&1
      set /a failed+=1
      echo   !ID!: download failed
    ) else (
      set /a fetched+=1
      set /a mark=fetched%%25
      if !mark!==0 echo   !fetched! downloaded so far
    )
  )
)
echo.
echo Done: !fetched! picture^(s^) downloaded, !failed! failed, in "%DEST%"
echo A failure here is the picture source ^(ygoprodeck.com^), not the game: run again to fill gaps.
pause

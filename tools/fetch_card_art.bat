@echo off
rem Card art for the Crash Town demo, with nothing installed.
rem
rem Double-click this file. It downloads the card pictures into the game's own
rem folder (%APPDATA%\Godot\app_userdata\Over the Nexus - Modern Remake\cardart\)
rem and says where they went. Nothing needs installing; PowerShell is part of
rem Windows.
rem
rem Optional, from a command prompt:
rem   fetch_card_art.bat -Count 20              first twenty cards only
rem   fetch_card_art.bat -Ids 89631139,46986414 just these cards
rem
rem The pictures belong to Konami and are served by ygoprodeck.com, which is not
rem ours: if it is unreachable the script says so per card instead of pretending.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0fetch_card_art.ps1" %*
echo.
pause

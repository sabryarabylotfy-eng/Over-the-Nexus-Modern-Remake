# Card art for the Crash Town demo, with nothing installed.
#
# The pictures are Konami's and are served by YGOPRODeck, so they are never
# shipped with the game: this script downloads them onto your own machine, into
# the folder the game itself looks in. It is the Windows path that needs no
# Python - run fetch_card_art.bat, or run this file from PowerShell.
#
#   .\fetch_card_art.ps1                 # every card in the list, into the game's folder
#   .\fetch_card_art.ps1 -Count 20       # just the first 20, a minute's work
#   .\fetch_card_art.ps1 -Ids 89631139,46986414
#   .\fetch_card_art.ps1 -Dir C:\some\folder
#
# The folder it writes to is the game's own user data folder:
#   %APPDATA%\Godot\app_userdata\Over the Nexus - Modern Remake\cardart\
# The game looks there first, then in a cardart\ folder beside the executable,
# so either place works and nothing needs moving afterwards.

param(
    [string]$Ids = "",
    [int]$Count = 0,
    [string]$IdsFile = "",
    [string]$Dir = ""
)

$ErrorActionPreference = "Stop"
$Project = "Over the Nexus - Modern Remake"
$UrlTemplate = "https://images.ygoprodeck.com/images/cards/{0}.jpg"
$SleepMs = 150

if ([string]::IsNullOrWhiteSpace($Dir)) {
    $Dir = Join-Path $env:APPDATA (Join-Path "Godot\app_userdata\$Project" "cardart")
}

if ([string]::IsNullOrWhiteSpace($IdsFile)) {
    $IdsFile = Join-Path $PSScriptRoot "card_ids.txt"
}

$cardIds = @()
if (-not [string]::IsNullOrWhiteSpace($Ids)) {
    $cardIds = $Ids.Split(",") | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne "" }
} elseif (Test-Path $IdsFile) {
    $cardIds = Get-Content $IdsFile | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne "" }
} else {
    Write-Host "No card list found. Pass -Ids 89631139,46986414 or put card_ids.txt beside this script."
    exit 1
}

if ($Count -gt 0 -and $cardIds.Count -gt $Count) {
    $cardIds = $cardIds[0..($Count - 1)]
}

New-Item -ItemType Directory -Force -Path $Dir | Out-Null

Write-Host "Card art for Over the Nexus"
Write-Host "  from: $UrlTemplate"
Write-Host "  into: $Dir"
Write-Host "  cards: $($cardIds.Count)"
Write-Host ""
Write-Host "The pictures belong to Konami and are served by ygoprodeck.com. They are"
Write-Host "downloaded one at a time, and anything already on disk is skipped."
Write-Host ""

$fetched = 0
$have = 0
$failed = 0
$index = 0

foreach ($cardId in $cardIds) {
    $index++
    $target = Join-Path $Dir "$cardId.jpg"
    if ((Test-Path $target) -and ((Get-Item $target).Length -gt 1024)) {
        $have++
        continue
    }
    try {
        $response = Invoke-WebRequest -Uri ($UrlTemplate -f $cardId) -UseBasicParsing -TimeoutSec 20 -UserAgent "over-the-nexus-local-card-art"
        if ($response.RawContentLength -lt 1024) {
            throw "response was only $($response.RawContentLength) bytes"
        }
        [System.IO.File]::WriteAllBytes($target, $response.Content)
        $fetched++
        if ($fetched % 10 -eq 0) {
            Write-Host "  $index/$($cardIds.Count): fetched $fetched, already had $have, failed $failed"
        }
        Start-Sleep -Milliseconds $SleepMs
    } catch {
        $failed++
        Write-Host "  $cardId : $($_.Exception.Message)"
    }
}

Write-Host ""
Write-Host "Done. Fetched $fetched, already had $have, failed $failed."
Write-Host "They are in: $Dir"
if ($failed -gt 0) {
    Write-Host ""
    Write-Host "$failed card(s) could not be downloaded. That is the picture source, not"
    Write-Host "your game: ygoprodeck.com is not ours and can be slow or gone. The cards"
    Write-Host "already downloaded still draw; run this again later to fill the gaps."
    exit 1
}
Write-Host "Start the game and the cards will draw their pictures."

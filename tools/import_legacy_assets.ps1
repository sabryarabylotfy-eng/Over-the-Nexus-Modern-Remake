param(
    [Parameter(Mandatory = $true)]
    [string]$LegacyRepositoryPath
)

$ErrorActionPreference = "Stop"

$legacyRoot = (Resolve-Path -LiteralPath $LegacyRepositoryPath).Path
$projectRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot "..")).Path

$copyPlan = @(
    @{
        Source = Join-Path $legacyRoot "app/assets/cards"
        Destination = Join-Path $projectRoot "assets/local_legacy/cards"
        Pattern = "*.jpg"
        Recursive = $true
    },
    @{
        Source = Join-Path $legacyRoot "app/assets/cardback.png"
        Destination = Join-Path $projectRoot "assets/local_legacy"
        Pattern = $null
        Recursive = $false
    },
    @{
        Source = Join-Path $legacyRoot "app/decks"
        Destination = Join-Path $projectRoot "assets/local_legacy/decks"
        Pattern = "*.ydk"
        Recursive = $false
    },
    @{
        Source = Join-Path $legacyRoot "app/public/decks.json"
        Destination = Join-Path $projectRoot "assets/local_legacy"
        Pattern = $null
        Recursive = $false
    },
    @{
        Source = Join-Path $legacyRoot "app/public/demo-cards.json"
        Destination = Join-Path $projectRoot "assets/local_legacy"
        Pattern = $null
        Recursive = $false
    }
)

$copied = 0
$skipped = 0

foreach ($entry in $copyPlan) {
    if (-not (Test-Path -LiteralPath $entry.Source)) {
        Write-Warning "Source not found; skipping: $($entry.Source)"
        continue
    }

    if ($entry.Pattern) {
        New-Item -ItemType Directory -Force -Path $entry.Destination | Out-Null
        $files = Get-ChildItem -LiteralPath $entry.Source -File -Filter $entry.Pattern -Recurse:$entry.Recursive
        foreach ($file in $files) {
            $relative = if ($entry.Recursive) {
                $file.FullName.Substring($entry.Source.Length).TrimStart([IO.Path]::DirectorySeparatorChar, [IO.Path]::AltDirectorySeparatorChar)
            } else {
                $file.Name
            }
            $target = Join-Path $entry.Destination $relative
            $targetDirectory = Split-Path -Parent $target
            New-Item -ItemType Directory -Force -Path $targetDirectory | Out-Null
            if (Test-Path -LiteralPath $target) {
                $skipped++
                continue
            }
            Copy-Item -LiteralPath $file.FullName -Destination $target
            $copied++
        }
    } else {
        New-Item -ItemType Directory -Force -Path $entry.Destination | Out-Null
        $target = Join-Path $entry.Destination (Split-Path -Leaf $entry.Source)
        if (Test-Path -LiteralPath $target) {
            $skipped++
            continue
        }
        Copy-Item -LiteralPath $entry.Source -Destination $target
        $copied++
    }
}

Write-Host "Legacy asset import complete."
Write-Host "Copied: $copied file(s)"
Write-Host "Skipped existing files: $skipped file(s)"
Write-Host "Source repository was only read; no source files were modified."
Write-Host "Destination: $(Join-Path $projectRoot 'assets/local_legacy')"

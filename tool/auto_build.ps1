<#
.SYNOPSIS
    Senior Flutter/Android automated verification & build runner for Koto Live.
.EXAMPLE
    .\tool\auto_build.ps1                # Run format, analyze, test, and build Android APK
    .\tool\auto_build.ps1 -Release       # Build obfuscated release APK + symbols
    .\tool\auto_build.ps1 -Watch         # Watch lib/ and auto-analyze + test on file changes
#>
param(
    [switch]$Release,
    [switch]$SkipBuild,
    [switch]$Watch
)

$ErrorActionPreference = 'Stop'

function Invoke-QualityGate {
    Write-Host "`n[1/3] Checking Dart formatting..." -ForegroundColor Cyan
    dart format --output=none --set-exit-if-changed lib test

    Write-Host "`n[2/3] Running Flutter analyzer (--fatal-infos)..." -ForegroundColor Cyan
    flutter analyze --fatal-infos

    Write-Host "`n[3/3] Running Flutter tests (randomized order)..." -ForegroundColor Cyan
    flutter test --test-randomize-ordering-seed random
}

if ($Watch) {
    Write-Host "Watching lib/ and test/ for changes. Press Ctrl+C to stop." -ForegroundColor Yellow
    $watcher = New-Object System.IO.FileSystemWatcher
    $watcher.Path = (Resolve-Path ".").Path
    $watcher.Filter = "*.dart"
    $watcher.IncludeSubdirectories = $true
    $watcher.EnableRaisingEvents = $true

    $lastRun = [DateTime]::MinValue
    while ($true) {
        $change = $watcher.WaitForChanged([System.IO.WatcherChangeTypes]::Changed, 1000)
        if (-not $change.TimedOut) {
            if ($change.Name -match '^(lib|test)[\\/]') {
                $now = Get-Date
                if (($now - $lastRun).TotalSeconds -ge 2) {
                    $lastRun = $now
                    Write-Host "`nChange detected: $($change.Name)" -ForegroundColor Green
                    try {
                        flutter analyze
                        flutter test
                        Write-Host "PASS ($(Get-Date -Format 'HH:mm:ss'))" -ForegroundColor Green
                    } catch {
                        Write-Host "FAILED: $_" -ForegroundColor Red
                    }
                }
            }
        }
    }
    return
}

Invoke-QualityGate

if (-not $SkipBuild) {
    if ($Release) {
        Write-Host "`nBuilding obfuscated Android Release APK..." -ForegroundColor Cyan
        flutter build apk --release --obfuscate --split-debug-info=build/symbols/android
    } else {
        Write-Host "`nBuilding Android Debug APK..." -ForegroundColor Cyan
        flutter build apk --debug
    }
    Write-Host "`nAuto-build complete!" -ForegroundColor Green
}

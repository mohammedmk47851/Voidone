<#
.SYNOPSIS
    Verifies that a packaged VoidOne build starts, initializes its database,
    reaches its Qt event loop, and does not report a fatal startup error.

.DESCRIPTION
    The script waits for a marker written from a QTimer callback after
    app.exec() has entered Qt's event loop, verifies database initialization,
    then checks the process remains alive without fatal startup markers.

    VoidOne stores diagnostics in %LOCALAPPDATA%\VoidOne_app\VoidOne\logs and its
    database in %APPDATA%\VoidOne_app\VoidOne. QStandardPaths resolves those
    locations through SHGetKnownFolderPath on Windows, which ignores APPDATA and
    LOCALAPPDATA overrides, so the script cleans the real per-user state between
    iterations instead of pretending to use an isolated profile.

    The application is started with UseShellExecute=false and without redirected
    pipes, so its stderr is inherited by the runner log and the script never
    blocks on an unread pipe.

.PARAMETER ExePath
    Path to the packaged VoidOne.exe.

.PARAMETER Iterations
    Number of sequential cold starts to verify. Defaults to 1.

.PARAMETER TimeoutSeconds
    Maximum time to wait for the Qt event-loop marker. Defaults to 30.

.PARAMETER SettleSeconds
    Time to let the application run after the marker appears so that delayed
    QML, database, or renderer failures surface. Defaults to 5.

.PARAMETER ExpectedVersion
    Optional application version that must appear in the startup log.

.PARAMETER ExpectedQtVersion
    Optional Qt version that must appear in the startup log.

.PARAMETER DiagnosticsDirectory
    Optional directory that receives logs and crash dumps.

.PARAMETER AllowLocalProfileReset
    Permits the script to delete the current user's VoidOne logs, lock file, and
    database outside GitHub Actions. This is destructive to local VoidOne state,
    so it must be requested explicitly.

.EXAMPLE
    ./scripts/ci/Test-VoidOneStartup.ps1 -ExePath package/VoidOne.exe -Iterations 3
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string] $ExePath,

    [ValidateRange(1, 50)]
    [int] $Iterations = 1,

    [ValidateRange(5, 300)]
    [int] $TimeoutSeconds = 30,

    [ValidateRange(0, 120)]
    [int] $SettleSeconds = 5,

    [string] $ExpectedVersion,

    [string] $ExpectedQtVersion,

    [string] $DiagnosticsDirectory,

    [switch] $AllowLocalProfileReset
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$fatalPatterns = @(
    '\[UI-FATAL\]',
    '\[Memory-FATAL\]',
    '\[Exception-FATAL\]',
    '\[FATAL\]',
    '\[Database\] Initialization failed',
    '\[CRITICAL\]',
    'no Qt platform plugin could be initialized',
    'Failed to create RHI',
    'QQmlApplicationEngine failed to load component',
    'QQmlComponent: Component is not ready',
    'Failed to load component',
    'module .+ is not installed',
    'Cannot load library .+\.dll',
    'qrc:/.+\.qml:\d+:\d+: .*error',
    'QML .* failed'
)

function Write-Section {
    param([Parameter(Mandatory = $true)][string] $Text)
    Write-Host ''
    Write-Host "=== $Text ==="
}

function Test-StartupLogValue {
    param(
        [Parameter(Mandatory = $true)][string] $LogText,
        [Parameter(Mandatory = $true)][string] $Label,
        [Parameter(Mandatory = $true)][string] $Expected
    )

    # QDebug quotes QString values (such as applicationVersion()) but writes
    # const char* values (such as QT_VERSION_STR) unquoted. Accept either exact
    # rendering and require the full value at the end of the labeled log line.
    $escaped = [regex]::Escape($Expected)
    $pattern = '(?m)^.*\b' + [regex]::Escape($Label) + '\s+:\s+(?:"' + $escaped + '"|' + $escaped + ')\s*$'
    return $LogText -match $pattern
}

function Copy-Diagnostics {
    param(
        [Parameter(Mandatory = $true)][string] $Source,
        [Parameter(Mandatory = $true)][string] $Destination,
        [Parameter(Mandatory = $true)][string] $Prefix
    )

    if (-not (Test-Path -LiteralPath $Source)) {
        return
    }

    Get-ChildItem -LiteralPath $Source -File -ErrorAction SilentlyContinue |
        ForEach-Object {
            Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $Destination "$Prefix-$($_.Name)") -Force -ErrorAction SilentlyContinue
        }
}

function Stop-VoidOneProcess {
    param([Parameter(Mandatory = $true)][System.Diagnostics.Process] $Process)

    try {
        $Process.Kill()
    } catch {
        # The process may have exited between the liveness check and Kill().
    }

    if (-not $Process.WaitForExit(15000)) {
        throw 'VoidOne process did not exit after Kill().'
    }
}

$exe = (Resolve-Path -LiteralPath $ExePath).Path
if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) {
    throw "VoidOne executable was not found: $ExePath"
}

if ([string]::IsNullOrWhiteSpace($env:LOCALAPPDATA) -or [string]::IsNullOrWhiteSpace($env:APPDATA)) {
    throw 'LOCALAPPDATA and APPDATA must be defined to locate the VoidOne profile.'
}

if ($env:GITHUB_ACTIONS -ne 'true' -and -not $AllowLocalProfileReset) {
    throw 'Refusing to reset the local VoidOne profile outside GitHub Actions. Pass -AllowLocalProfileReset to override.'
}

$exeDirectory = Split-Path -Parent $exe
$localRoot = Join-Path $env:LOCALAPPDATA 'VoidOne_app\VoidOne'
$roamingRoot = Join-Path $env:APPDATA 'VoidOne_app\VoidOne'
$logDirectory = Join-Path $localRoot 'logs'
$logFile = Join-Path $logDirectory 'voidone_enterprise.log'
$markerFile = Join-Path $logDirectory 'voidone_bootstrap.ok'
$eventLoopMarkerFile = Join-Path $logDirectory 'voidone_event_loop.ok'
$lockFile = Join-Path $roamingRoot 'voidone_enterprise.lock'
$databaseFile = Join-Path $roamingRoot 'voidone.db'

if (-not [string]::IsNullOrWhiteSpace($DiagnosticsDirectory)) {
    New-Item -ItemType Directory -Force -Path $DiagnosticsDirectory | Out-Null
    $DiagnosticsDirectory = (Resolve-Path -LiteralPath $DiagnosticsDirectory).Path
} else {
    $DiagnosticsDirectory = Join-Path $env:TEMP 'voidone-startup-diagnostics'
    New-Item -ItemType Directory -Force -Path $DiagnosticsDirectory | Out-Null
}

Write-Host "Executable : $exe"
Write-Host "Diagnostics: $DiagnosticsDirectory"
Write-Host "Iterations : $Iterations"
Write-Host "Qt platform: $env:QT_QPA_PLATFORM"

for ($iteration = 1; $iteration -le $Iterations; $iteration++) {
    Write-Section "Startup iteration $iteration of $Iterations"

    Remove-Item -LiteralPath $logDirectory -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $lockFile -Force -ErrorAction SilentlyContinue
    if ($iteration -eq 1) {
        Remove-Item -LiteralPath $databaseFile -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath "$databaseFile-wal" -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath "$databaseFile-shm" -Force -ErrorAction SilentlyContinue
    }

    $startInfo = New-Object System.Diagnostics.ProcessStartInfo
    $startInfo.FileName = $exe
    $startInfo.WorkingDirectory = $exeDirectory
    $startInfo.UseShellExecute = $false

    $process = New-Object System.Diagnostics.Process
    $process.StartInfo = $startInfo
    if (-not $process.Start()) {
        throw "Failed to start $exe."
    }

    $started = $false
    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)

    while ((Get-Date) -lt $deadline) {
        Start-Sleep -Milliseconds 250
        $process.Refresh()
        if ($process.HasExited) {
            break
        }
        if ((Test-Path -LiteralPath $markerFile -PathType Leaf) -and
            (Test-Path -LiteralPath $eventLoopMarkerFile -PathType Leaf) -and
            (Test-Path -LiteralPath $logFile -PathType Leaf)) {
            $started = $true
            break
        }
    }

    if ($process.HasExited) {
        [void] $process.WaitForExit()
        $exitCode = $process.ExitCode
        Copy-Diagnostics -Source $logDirectory -Destination $DiagnosticsDirectory -Prefix "iteration-$iteration"
        $process.Dispose()
        throw "VoidOne exited during startup with code $exitCode."
    }

    if (-not $started) {
        Stop-VoidOneProcess -Process $process
        Copy-Diagnostics -Source $logDirectory -Destination $DiagnosticsDirectory -Prefix "iteration-$iteration"
        $process.Dispose()
        throw "VoidOne did not enter the Qt event loop within $TimeoutSeconds seconds."
    }

    $databaseReady = $false
    $databaseDeadline = (Get-Date).AddSeconds($TimeoutSeconds)
    while ((Get-Date) -lt $databaseDeadline) {
        $process.Refresh()
        if ($process.HasExited) {
            [void] $process.WaitForExit()
            $exitCode = $process.ExitCode
            Copy-Diagnostics -Source $logDirectory -Destination $DiagnosticsDirectory -Prefix "iteration-$iteration"
            $process.Dispose()
            throw "VoidOne exited with code $exitCode while initializing its database."
        }

        if (Test-Path -LiteralPath $databaseFile -PathType Leaf) {
            try {
                $probe = Get-Content -LiteralPath $logFile -Raw -ErrorAction Stop
            } catch {
                $probe = $null
            }
            if ($probe -match '\[Database\] Initializing SQLite storage') {
                $databaseReady = $true
                break
            }
        }

        Start-Sleep -Milliseconds 250
    }

    if (-not (Test-Path -LiteralPath $eventLoopMarkerFile -PathType Leaf)) {
        Copy-Diagnostics -Source $logDirectory -Destination $DiagnosticsDirectory -Prefix "iteration-$iteration"
        Stop-VoidOneProcess -Process $process
        $process.Dispose()
        throw 'VoidOne did not create the post-event-loop marker.'
    }

    if (-not $databaseReady) {
        Copy-Diagnostics -Source $logDirectory -Destination $DiagnosticsDirectory -Prefix "iteration-$iteration"
        Stop-VoidOneProcess -Process $process
        $process.Dispose()
        throw "VoidOne did not initialize its database within $TimeoutSeconds seconds."
    }

    if ($SettleSeconds -gt 0) {
        Start-Sleep -Seconds $SettleSeconds
        $process.Refresh()
        if ($process.HasExited) {
            [void] $process.WaitForExit()
            $exitCode = $process.ExitCode
            Copy-Diagnostics -Source $logDirectory -Destination $DiagnosticsDirectory -Prefix "iteration-$iteration"
            $process.Dispose()
            throw "VoidOne exited with code $exitCode after the bootstrap marker."
        }
    }

    $logText = $null
    for ($attempt = 1; $attempt -le 5; $attempt++) {
        try {
            $logText = Get-Content -LiteralPath $logFile -Raw -ErrorAction Stop
            break
        } catch {
            if ($attempt -eq 5) {
                Stop-VoidOneProcess -Process $process
                $process.Dispose()
                throw "Failed to read the startup log after 5 attempts: $($_.Exception.Message)"
            }
            Start-Sleep -Milliseconds 500
        }
    }

    if ([string]::IsNullOrWhiteSpace($logText)) {
        Copy-Diagnostics -Source $logDirectory -Destination $DiagnosticsDirectory -Prefix "iteration-$iteration"
        Stop-VoidOneProcess -Process $process
        $process.Dispose()
        throw 'VoidOne startup log is empty.'
    }

    foreach ($pattern in $fatalPatterns) {
        if ($logText -match $pattern) {
            Write-Host $logText
            Copy-Diagnostics -Source $logDirectory -Destination $DiagnosticsDirectory -Prefix "iteration-$iteration"
            Stop-VoidOneProcess -Process $process
            $process.Dispose()
            throw "VoidOne startup log matched fatal pattern '$pattern'."
        }
    }

    if ($logText -notmatch '\[Database\] Initializing SQLite storage') {
        Copy-Diagnostics -Source $logDirectory -Destination $DiagnosticsDirectory -Prefix "iteration-$iteration"
        Stop-VoidOneProcess -Process $process
        $process.Dispose()
        throw 'VoidOne did not log database initialization.'
    }

    if (-not (Test-Path -LiteralPath $databaseFile -PathType Leaf)) {
        Copy-Diagnostics -Source $logDirectory -Destination $DiagnosticsDirectory -Prefix "iteration-$iteration"
        Stop-VoidOneProcess -Process $process
        $process.Dispose()
        throw "VoidOne did not create its database at $databaseFile."
    }

    if (-not [string]::IsNullOrWhiteSpace($ExpectedVersion) -and
        -not (Test-StartupLogValue -LogText $logText -Label 'Version' -Expected $ExpectedVersion)) {
        Copy-Diagnostics -Source $logDirectory -Destination $DiagnosticsDirectory -Prefix "iteration-$iteration"
        Stop-VoidOneProcess -Process $process
        $process.Dispose()
        throw "Startup log does not report the expected application version '$ExpectedVersion'."
    }

    if (-not [string]::IsNullOrWhiteSpace($ExpectedQtVersion) -and
        -not (Test-StartupLogValue -LogText $logText -Label 'Qt' -Expected $ExpectedQtVersion)) {
        Copy-Diagnostics -Source $logDirectory -Destination $DiagnosticsDirectory -Prefix "iteration-$iteration"
        Stop-VoidOneProcess -Process $process
        $process.Dispose()
        throw "Startup log does not report the expected Qt version '$ExpectedQtVersion'."
    }

    Copy-Diagnostics -Source $logDirectory -Destination $DiagnosticsDirectory -Prefix "iteration-$iteration"

    Stop-VoidOneProcess -Process $process
    $process.Dispose()

    Remove-Item -LiteralPath $lockFile -Force -ErrorAction SilentlyContinue
    Write-Host "Iteration $iteration entered the Qt event loop and was stopped cleanly."
}

Write-Section 'Startup verification passed'
Write-Host "$Iterations iteration(s) entered the Qt event loop without fatal startup errors."

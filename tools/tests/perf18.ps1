param(
    [ValidateSet('Full','Quick','Effects')][string]$Mode = 'Full',
    [ValidateRange(1,30)][int]$Rounds = 10,
    [ValidateSet(180,300)][int]$Seconds = 180,
    [ValidateSet(20,30,60)][int]$Hz = 20,
    [ValidateRange(1,3600)][int]$QuickFrames = 600,
    [ValidatePattern('^[a-zA-Z0-9_-]+$')][string]$Label = 'arena18',
    [string]$Project = 'game'
)
# Native Godot headless CPU costs only. Quick runs are partial replays,
# excluded from full-match results. All seeds are printed with the timings.
$ErrorActionPreference = 'Stop'
$base = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
$engine = if ($env:GODOT) { $env:GODOT } else { (Get-Command godot -CommandType Application -ErrorAction Stop).Source }
$scriptFile = Join-Path $PSScriptRoot 'arena_perf18.gd'
$projectPath = if ([IO.Path]::IsPathRooted($Project)) { $Project } else { Join-Path $base $Project }
$projectPath = (Resolve-Path -LiteralPath $projectPath).Path
$checks = Join-Path $base 'checks'
[void][System.IO.Directory]::CreateDirectory($checks)
$stamp = $Mode.ToLowerInvariant()
$log = Join-Path $checks "$Label-$stamp.log"
$results = Join-Path $checks "$Label-$stamp.json"
$lock = [System.Threading.Mutex]::new($false, 'Local\WhiteCorridorArena18CPU')
if (-not $lock.WaitOne(0)) { throw 'Another arena benchmark is active' }
try {
    $limit = 0
    if ($Mode -eq 'Quick') {
        $Rounds = 1
        $limit = $QuickFrames
    }
    $runs = if ($Mode -eq 'Effects') { @('burn','distant') } else { @('arena') }
    $events = [System.Collections.Generic.List[object]]::new()
    $bad = $false
    $done = 0
    $matchCount = 0
    Set-Content -LiteralPath $log -Encoding UTF8 -Value "Profile $Mode, fixed step $Hz Hz, $projectPath"
    foreach ($kind in $runs) {
        $frameCap = ($Seconds+10)*$Hz*$Rounds+50
        & $engine --headless --path $projectPath --audio-driver Dummy --fixed-fps $Hz --quit-after $frameCap --script $scriptFile -- $kind "hz=$Hz" "rounds=$Rounds" "seconds=$Seconds" "sample=$limit" 2>&1 |
            ForEach-Object {
                $line = "$_"
                Add-Content -LiteralPath $log -Encoding UTF8 -Value $line
                if ($line -match 'SCRIPT ERROR:|ERROR:|leaked at exit') { $bad = $true }
                if ($line -match '^(BURN18|DISTANT18|ARENA18|ARENA18_TOTAL) (\{.+\})$') {
                    $event = $Matches[1]
                    $item = ConvertFrom-Json -InputObject $Matches[2]
                    $events.Add([pscustomobject]@{ event = $event; data = $item })
                    if ($event -eq 'ARENA18') {
                        $matchCount++
                        Write-Output ("Match {0}  {1}s  {2} shots  {3} wrecks  CPU tick P95 {4} us  sim {5} us  effects {6} us" -f $item.index,$item.elapsed,$item.shots,$item.wrecks,$item.tick.p95_us,$item.simulation.p95_us,$item.fx.p95_us)
                    } else {
                        if ($event -eq 'ARENA18_TOTAL') { $done++ }
                        Write-Output $line
                    }
                } else { Write-Output $line }
            }
        if ($LASTEXITCODE -ne 0 -or $bad) { throw "Replay failed. Check $log" }
    }
    if ($Mode -eq 'Effects') {
        if ($events.Count -ne 8) { throw "Incomplete effects run. Check $log" }
    } elseif ($matchCount -ne $Rounds -or $done -ne 1) {
        throw "Incomplete replay. Check $log"
    }
    ConvertTo-Json -InputObject $events -Depth 8 | Set-Content -LiteralPath $results -Encoding UTF8
    Write-Output "Saved $results"
} finally {
    $lock.ReleaseMutex()
    $lock.Dispose()
}

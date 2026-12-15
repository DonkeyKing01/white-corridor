param(
    [string[]]$Projects = @('game'),
    [int]$Gpu = 0,
    [ValidateSet('standard','smooth')][string]$Quality = 'standard',
    [ValidateSet('west','east')][string]$Front = 'west',
    [switch]$ABBA
)
$ErrorActionPreference = 'Stop'
$workspace = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
$engine = if ($env:GODOT) { $env:GODOT } else { (Get-Command godot -CommandType Application -ErrorAction Stop).Source }
$scriptFile = Join-Path $PSScriptRoot 'valley_perf.gd'
if ($ABBA) {
    if ($Projects.Count -ne 2) { throw 'ABBA requires two projects' }
    $Projects = @($Projects[0], $Projects[1], $Projects[1], $Projects[0])
}
$lock = [System.Threading.Mutex]::new($false, 'Local\WhiteCorridorValleyPerf')
if (-not $lock.WaitOne(0)) { throw 'Another valley benchmark is active' }
try {
    $run = 0
    foreach ($project in $Projects) {
        $run++
        $path = if ([IO.Path]::IsPathRooted($project)) { $project } else { Join-Path $workspace $project }
        $path = (Resolve-Path -LiteralPath $path).Path
        if (-not (Test-Path -LiteralPath (Join-Path $path '.godot/imported'))) { throw "Import required for $path" }
        Write-Output "VALLEY_RUN $run $path"
        $results = 0
        $errorsFound = $false
        & $engine --path $path --windowed --resolution 1280x720 --position '30000,30000' --disable-vsync --audio-driver Dummy --rendering-driver vulkan --gpu-index $Gpu --fixed-fps 30 --quit-after 430 --script $scriptFile -- $Quality $Front 2>&1 |
            ForEach-Object {
                $line = "$_"
                if ($line.StartsWith('VALLEY_PERF ')) { $results++ }
                if ($line -match 'SCRIPT ERROR:|^ERROR:') { $errorsFound = $true }
                Write-Output $line
            }
        if ($LASTEXITCODE -ne 0 -or $results -ne 2 -or $errorsFound) { throw "Benchmark failed on $path" }
    }
} finally {
    $lock.ReleaseMutex()
    $lock.Dispose()
}

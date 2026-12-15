$ErrorActionPreference = 'Stop'
$project = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$gamePath = Join-Path $project 'game'
$checks = Join-Path $project 'checks\models14'
New-Item -ItemType Directory -Path $checks -Force | Out-Null
$engine = if ($env:GODOT) { $env:GODOT } else { (Get-Command godot -CommandType Application -ErrorAction Stop).Source }
foreach ($run in @(@('proof14.gd','1400x820','proof.log'), @('verify_lod.gd','1280x720','lod.log'))) {
    $scriptPath = Join-Path $PSScriptRoot $run[0]
    $logPath = Join-Path $checks $run[2]
    $arguments = @('--path', ('"{0}"' -f $gamePath), '--resolution', $run[1], '--position','-5000,-5000', '--audio-driver','Dummy', '--log-file', ('"{0}"' -f $logPath), '--script', ('"{0}"' -f $scriptPath))
    $process = Start-Process -FilePath $engine -WindowStyle Hidden -ArgumentList $arguments -PassThru -Wait
    Get-Content -LiteralPath $logPath
    if ($process.ExitCode -ne 0 -or (Select-String -LiteralPath $logPath -Pattern 'ERROR:')) {
        throw "Vehicle rendering test failed. See $logPath"
    }
}

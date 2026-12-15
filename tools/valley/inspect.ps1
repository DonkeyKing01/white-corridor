$ErrorActionPreference="Stop"
$engine = if ($env:GODOT) { $env:GODOT } else { (Get-Command godot -CommandType Application -ErrorAction Stop).Source }
$game=(Resolve-Path "$PSScriptRoot/../../game").Path
Start-Process -FilePath $engine -WindowStyle Hidden -ArgumentList @('--path', ('"{0}"' -f $game), '--script', ('"{0}"' -f "$PSScriptRoot/inspect.gd"),'--position','-3500,-3500','--resolution','1280x800','--quit-after','320') -RedirectStandardOutput "$PSScriptRoot/inspect.log" -RedirectStandardError "$PSScriptRoot/inspect.err" -Wait -PassThru | Select-Object ExitCode
Get-Content "$PSScriptRoot/inspect.log","$PSScriptRoot/inspect.err" -TotalCount 32

$ErrorActionPreference = "Stop"
$game = (Resolve-Path "$PSScriptRoot/../../game").Path
$engine = if ($env:GODOT) { $env:GODOT } else { (Get-Command godot -CommandType Application -ErrorAction Stop).Source }
$process = Start-Process -FilePath $engine -WindowStyle Hidden -ArgumentList @('--path', ('"{0}"' -f $game), '--script', ('"{0}"' -f "$PSScriptRoot/treeview.gd"), '--position', '-3000,-3000', '--resolution', '1280x800', '--quit-after', '140') -RedirectStandardOutput "$PSScriptRoot/treeview.log" -RedirectStandardError "$PSScriptRoot/treeview.err" -Wait -PassThru
Get-Content "$PSScriptRoot/treeview.log", "$PSScriptRoot/treeview.err"


# Local offline WinRT synthesis of the original crew dialogue.
param([Parameter(Mandatory=$true)][string]$Manifest,[Parameter(Mandatory=$true)][string]$OutDir)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Runtime.WindowsRuntime
$null = [Windows.Media.SpeechSynthesis.SpeechSynthesizer,Windows.Media.SpeechSynthesis,ContentType=WindowsRuntime]
$null = [Windows.Media.SpeechSynthesis.SpeechSynthesisStream, Windows.Media.SpeechSynthesis,ContentType=WindowsRuntime]
$asTask = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Length -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation' + [char]96 + '1' } | Select-Object -First 1
$sync = $asTask.MakeGenericMethod([Windows.Media.SpeechSynthesis.SpeechSynthesisStream])
$tts = [Windows.Media.SpeechSynthesis.SpeechSynthesizer]::new()
$speakers = [Windows.Media.SpeechSynthesis.SpeechSynthesizer]::AllVoices
New-Item -ItemType Directory -Path $OutDir -Force | Out-Null
$rows = Get-Content -Encoding UTF8 -Raw -LiteralPath $Manifest | ConvertFrom-Json
foreach ($row in $rows) {
    $voice = $speakers | Where-Object DisplayName -eq ("Microsoft "+$row.voice) | Select-Object -First 1
    if (-not $voice) { throw "Local voice unavailable $($row.voice)" }
    $tts.Voice = $voice
    $tts.Options.SpeakingRate = [double]$row.rate
    $tts.Options.AudioPitch = [double]$row.pitch
    $job = $sync.Invoke($null,@($tts.SynthesizeTextToStreamAsync($row.text)))
    $spoken = $job.GetAwaiter().GetResult()
    $stream = [System.IO.WindowsRuntimeStreamExtensions]::AsStreamForRead($spoken)
    $output = [IO.File]::Create((Join-Path $OutDir ($row.id + '.wav')))
    try { $stream.CopyTo($output) } finally { $output.Dispose(); $stream.Dispose(); $spoken.Dispose() }
}
$tts.Dispose()
Write-Output "Rendered $($rows.Count) utterances"

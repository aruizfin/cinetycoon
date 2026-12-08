# Runs a Python script in a NEW background Blender process (never touches an open Blender window).
# The Store build of Blender only starts through its app alias; extra "-- args" get lost on the way,
# so scripts read their settings from scripts\job.json instead.
# Usage: .\run-blender.ps1 -Script <py> [-Job '<json>'] [-TimeoutSec 900]
param(
    [Parameter(Mandatory = $true)][string]$Script,
    [string]$Job = "",
    [int]$TimeoutSec = 900
)
$launcher = Join-Path $env:LOCALAPPDATA "Microsoft\WindowsApps\blender-launcher.exe"
if ($Job) { Set-Content -Path (Join-Path (Split-Path $Script) "job.json") -Value $Job -Encoding UTF8 }
$before = @(Get-Process blender -ErrorAction SilentlyContinue | ForEach-Object { $_.Id })
$t0 = Get-Date
Start-Process -FilePath $launcher -ArgumentList @('-b', '--factory-startup', '--python', "`"$Script`"") | Out-Null
$new = $null
for ($i = 0; $i -lt 60 -and -not $new; $i++) {
    Start-Sleep -Milliseconds 250
    $new = @(Get-Process blender -ErrorAction SilentlyContinue | Where-Object { $before -notcontains $_.Id })
    if ($new.Count -eq 0) { $new = $null }
}
if ($new) {
    try { $new | Wait-Process -Timeout $TimeoutSec -ErrorAction Stop } catch { "TIMEOUT after $TimeoutSec s; stopping"; $new | Stop-Process -Force -Confirm:$false }
} else { "no new blender process seen" }
"blender finished in {0:N1} s" -f ((Get-Date) - $t0).TotalSeconds

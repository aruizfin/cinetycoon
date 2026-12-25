# Like run-blender.ps1, but it waits for (and on timeout stops) only the Blender process started for THIS script.
# run-blender.ps1 treats every new blender.exe as its own, so with two threads rendering on one laptop it could wait
# for, or kill, the other thread's job. This one matches the new process by the script path in its command line.
# Usage: .\run-blender-own.ps1 -Script <py> [-Job '<json>'] [-TimeoutSec 900]
param(
    [Parameter(Mandatory = $true)][string]$Script,
    [string]$Job = "",
    [int]$TimeoutSec = 900
)
$launcher = Join-Path $env:LOCALAPPDATA "Microsoft\WindowsApps\blender-launcher.exe"
$full = (Resolve-Path $Script).Path
if ($Job) { Set-Content -Path (Join-Path (Split-Path $full) "job.json") -Value $Job -Encoding UTF8 }
$before = @(Get-Process blender -ErrorAction SilentlyContinue | ForEach-Object { $_.Id })
$t0 = Get-Date
Start-Process -FilePath $launcher -ArgumentList @('-b', '--factory-startup', '--python', "`"$full`"") | Out-Null
$mine = @()
for ($i = 0; $i -lt 120 -and $mine.Count -eq 0; $i++) {
    Start-Sleep -Milliseconds 250
    $mine = @(Get-CimInstance Win32_Process -Filter "Name = 'blender.exe'" -ErrorAction SilentlyContinue |
        Where-Object { ($before -notcontains $_.ProcessId) -and $_.CommandLine -and $_.CommandLine.Contains($full) } |
        ForEach-Object { Get-Process -Id $_.ProcessId -ErrorAction SilentlyContinue })
}
if ($mine.Count -gt 0) {
    "blender pid(s): " + (($mine | ForEach-Object { $_.Id }) -join ", ")
    try { $mine | Wait-Process -Timeout $TimeoutSec -ErrorAction Stop }
    catch { "TIMEOUT after $TimeoutSec s; stopping only pid(s) " + (($mine | ForEach-Object { $_.Id }) -join ", "); $mine | Stop-Process -Force -Confirm:$false }
} else { "no blender process with this script path seen" }
"blender finished in {0:N1} s" -f ((Get-Date) - $t0).TotalSeconds

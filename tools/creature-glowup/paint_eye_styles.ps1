# Repaints only the eye square of the Pellicano texture atlas for one of the 2026-12-25 eye options, on a copy of an
# existing atlas (every other pixel stays the same). Used by lowpoly_pellicano_eyes.py's game models.
# Windows PowerShell 5.1 + System.Drawing. The square is the LEFT eye (u = 0 is the inner side, toward the beak);
# the right eye mirrors its UVs. Usage:
#   & .\paint_eye_styles.ps1 -Base ..\gameready\v01\Pellicano_Atlas_v01.png -Style bright -Out <png>
# Styles: amber (a plain copy: the v01/v02 eye), bright, button, stars, cool.
param(
    [Parameter(Mandatory = $true)][string]$Base,
    [Parameter(Mandatory = $true)][ValidateSet("amber", "bright", "button", "stars", "cool")][string]$Style,
    [Parameter(Mandatory = $true)][string]$Out,
    [string]$Layout = (Join-Path $PSScriptRoot "pellicano_atlas.json")
)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

$L = Get-Content -Raw -Encoding UTF8 $Layout | ConvertFrom-Json
$e = $L.eye
$ex = [double]$e.x; $ey = [double]$e.y; $ew = [double]$e.w; $eh = [double]$e.h

function Get-Col([string]$hex, [int]$alpha = 255) {
    $h = $hex.TrimStart('#')
    return [System.Drawing.Color]::FromArgb($alpha, [Convert]::ToInt32($h.Substring(0, 2), 16),
        [Convert]::ToInt32($h.Substring(2, 2), 16), [Convert]::ToInt32($h.Substring(4, 2), 16))
}

$src = [System.Drawing.Image]::FromFile((Resolve-Path $Base).Path)
$bmp = New-Object System.Drawing.Bitmap($src.Width, $src.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.DrawImage($src, 0, 0, $src.Width, $src.Height)
$src.Dispose()
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias

# u, v in 0..1 inside the eye square (v = 1 at the top), r as a fraction of its width
function Add-Disc([string]$hex, [double]$u, [double]$v, [double]$r, [int]$alpha = 255) {
    $cx = $ex + $u * $ew; $cy = $ey + (1.0 - $v) * $eh; $rr = $r * $ew
    $br = New-Object System.Drawing.SolidBrush (Get-Col $hex $alpha)
    $g.FillEllipse($br, [single]($cx - $rr), [single]($cy - $rr), [single](2 * $rr), [single](2 * $rr))
    $br.Dispose()
}
function Add-Star([string]$hex, [double]$u, [double]$v, [double]$rOut, [double]$rIn) {
    $cx = $ex + $u * $ew; $cy = $ey + (1.0 - $v) * $eh
    $pts = New-Object 'System.Drawing.PointF[]' 10
    for ($i = 0; $i -lt 10; $i++) {
        $a = (90.0 + 36.0 * $i) * [math]::PI / 180.0
        $r = $(if ($i % 2 -eq 0) { $rOut } else { $rIn }) * $ew
        $pts[$i] = New-Object System.Drawing.PointF([single]($cx + $r * [math]::Cos($a)), [single]($cy - $r * [math]::Sin($a)))
    }
    $br = New-Object System.Drawing.SolidBrush (Get-Col $hex)
    $g.FillPolygon($br, $pts); $br.Dispose()
}
function Add-Ring([string]$hex, [int]$width, [int]$inset) {
    $pen = New-Object System.Drawing.Pen((Get-Col $hex), $width)
    $g.DrawEllipse($pen, [single]($ex + $inset), [single]($ey + $inset), [single]($ew - 2 * $inset), [single]($eh - 2 * $inset))
    $pen.Dispose()
}

if ($Style -ne "amber") {
    $rect = New-Object System.Drawing.Rectangle([int]$ex, [int]$ey, [int]$ew, [int]$eh)
    $g.SetClip($rect)
    switch ($Style) {
        "bright" {   # big warm-brown iris, big catchlights, a thin dark lash line along the top
            $g.Clear((Get-Col "#FFFFFF"))
            Add-Disc "#4A2A16" 0.47 0.45 0.31
            Add-Disc "#7A4A28" 0.47 0.45 0.275
            Add-Disc "#9C6638" 0.47 0.39 0.17 150
            Add-Disc "#1A1430" 0.47 0.45 0.16
            Add-Disc "#FFFFFF" 0.385 0.545 0.08
            Add-Disc "#FFFFFF" 0.545 0.365 0.037
            $pen = New-Object System.Drawing.Pen((Get-Col "#2B2430"), 18)
            $pen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round; $pen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
            $g.DrawArc($pen, [single]($ex + 10), [single]($ey + 10), [single]($ew - 20), [single]($eh - 20), [single]200, [single]140)
            $pen.Dispose()
            Add-Ring "#2B2B33" 5 4
        }
        "button" {   # glossy black glass bead: a faint lighter glow low down, two catchlights
            $g.Clear((Get-Col "#15111C"))
            Add-Disc "#2C2540" 0.5 0.3 0.3 150
            Add-Disc "#15111C" 0.5 0.55 0.26 200
            Add-Disc "#FFFFFF" 0.37 0.66 0.095
            Add-Disc "#FFFFFF" 0.6 0.33 0.04
        }
        "stars" {   # a gold star pupil with a dark orange rim and a pale centre, one catchlight
            $g.Clear((Get-Col "#FFFFFF"))
            Add-Star "#A8460A" 0.47 0.45 0.41 0.2
            Add-Star "#FFC21A" 0.47 0.45 0.36 0.17
            Add-Star "#FFE58A" 0.47 0.47 0.15 0.07
            Add-Disc "#FFFFFF" 0.38 0.58 0.055
            Add-Ring "#2B2B33" 5 4
        }
        "cool" {   # small teal iris under a half-closed grey-blue lid with a dark lid line
            $g.Clear((Get-Col "#FFFFFF"))
            Add-Disc "#1D6458" 0.47 0.41 0.215
            Add-Disc "#2F9C8A" 0.47 0.41 0.19
            Add-Disc "#5CC2AE" 0.47 0.37 0.1 160
            Add-Disc "#1A1430" 0.47 0.41 0.095
            Add-Disc "#FFFFFF" 0.425 0.47 0.035
            $yIn = $ey + (1.0 - 0.6) * $eh; $yOut = $ey + (1.0 - 0.62) * $eh
            $lid = [System.Drawing.PointF[]]@(
                (New-Object System.Drawing.PointF([single]$ex, [single]($ey - 2))),
                (New-Object System.Drawing.PointF([single]($ex + $ew), [single]($ey - 2))),
                (New-Object System.Drawing.PointF([single]($ex + $ew), [single]$yOut)),
                (New-Object System.Drawing.PointF([single]$ex, [single]$yIn)))
            $br = New-Object System.Drawing.SolidBrush (Get-Col "#CBD2E2"); $g.FillPolygon($br, $lid); $br.Dispose()
            $pen = New-Object System.Drawing.Pen((Get-Col "#1C1C21"), 9)
            $pen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round; $pen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
            $g.DrawLine($pen, [single]$ex, [single]$yIn, [single]($ex + $ew), [single]$yOut); $pen.Dispose()
            Add-Ring "#2B2B33" 6 4
        }
    }
    $g.ResetClip()
}
$g.Dispose()
$dir = Split-Path -Parent $Out
if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Force $dir | Out-Null }
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
"painted $Style -> $Out"

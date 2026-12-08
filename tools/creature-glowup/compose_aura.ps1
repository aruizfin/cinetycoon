# Review sheet for the aura mock-up: big hero still + two smaller angles, title and footer.
# Usage: .\compose_aura.ps1 -Dir <aura\v01> -Version v01
param(
    [Parameter(Mandatory = $true)][string]$Dir,
    [string]$Version = "v01"
)
Add-Type -AssemblyName System.Drawing

function Save-Jpeg([System.Drawing.Image]$img, [string]$path, [int]$quality = 90) {
    $codec = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq "image/jpeg" }
    $ep = New-Object System.Drawing.Imaging.EncoderParameters 1
    $ep.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter ([System.Drawing.Imaging.Encoder]::Quality), ([long]$quality)
    $img.Save($path, $codec, $ep)
}

$hero = [System.Drawing.Image]::FromFile((Join-Path $Dir "Pellicano_aura_${Version}_hero.png"))
$left = [System.Drawing.Image]::FromFile((Join-Path $Dir "Pellicano_aura_${Version}_left34.png"))
$back = [System.Drawing.Image]::FromFile((Join-Path $Dir "Pellicano_aura_${Version}_back34.png"))

$W = 1600; $headH = 64; $footH = 56
$H = $headH + 900 + 450 + $footH
$bmp = New-Object System.Drawing.Bitmap $W, $H
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = "AntiAlias"; $g.InterpolationMode = "HighQualityBicubic"; $g.TextRenderingHint = "AntiAliasGridFit"
$g.Clear([System.Drawing.Color]::FromArgb(255, 14, 14, 24))

$fTitle = New-Object System.Drawing.Font("Segoe UI Semibold", 22)
$fSmall = New-Object System.Drawing.Font("Segoe UI", 14)
$fTag = New-Object System.Drawing.Font("Segoe UI Semibold", 13)
$white = [System.Drawing.Brushes]::White
$soft = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 190, 205, 225))
$gold = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 255, 200, 40))

$g.DrawString("Ciak Ciak Pellicano  -  Legendary aura mock-up $Version", $fTitle, $white, 18, 12)
$g.DrawString("Blender mock-up; in game these are Roblox effects", $fSmall, $soft, 1050, 22)

$g.DrawImage($hero, 0, $headH, 1600, 900)
$g.DrawImage($left, 0, $headH + 900, 800, 450)
$g.DrawImage($back, 800, $headH + 900, 800, 450)
$pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(255, 14, 14, 24)), 4
$g.DrawLine($pen, 800, $headH + 900, 800, $headH + 1350)
$g.DrawLine($pen, 0, $headH + 900, 1600, $headH + 900)

$labelBg = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(170, 10, 10, 18))
# parentheses matter: in an array literal the comma binds tighter than +
foreach ($l in @(@("3/4 right", 0, $headH), @("3/4 left, low", 0, ($headH + 900)), @("back 3/4", 800, ($headH + 900)))) {
    $sz = $g.MeasureString($l[0], $fTag)
    $g.FillRectangle($labelBg, $l[1] + 10, $l[2] + 10, $sz.Width + 12, $sz.Height + 6)
    $g.DrawString($l[0], $fTag, $white, $l[1] + 16, $l[2] + 13)
}

$y = $headH + 1350 + 14
$g.DrawString("Creature unchanged: 3,988 triangles.   Projector light FFF4D6 + 96D2FF.   Thin gold outline = Legendary.   Gold glow and gold particles = Mythic only.", $fSmall, $soft, 18, $y)

$sheet = Join-Path $Dir "Pellicano_aura_${Version}_sheet.jpg"
Save-Jpeg $bmp $sheet 90
Save-Jpeg $hero (Join-Path $Dir "Pellicano_aura_${Version}_hero.jpg") 90
$g.Dispose(); $bmp.Dispose(); $hero.Dispose(); $left.Dispose(); $back.Dispose()
"sheet: $sheet"

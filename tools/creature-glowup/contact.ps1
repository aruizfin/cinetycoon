# Quick review sheet: all hero PNGs of a pass on a dark background (for checking, not for sharing).
param([string]$Dir, [string]$Tag, [string]$Out, [int]$Cell = 500)
Add-Type -AssemblyName System.Drawing
$files = Get-ChildItem $Dir -Filter "*_hero_$Tag.png" | Sort-Object Name
$cols = 4
$rows = [math]::Ceiling($files.Count / $cols)
$bmp = New-Object System.Drawing.Bitmap ($cols * $Cell), ($rows * $Cell)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.InterpolationMode = 'HighQualityBicubic'
$g.Clear([System.Drawing.Color]::FromArgb(255, 40, 34, 70))
$font = New-Object System.Drawing.Font('Segoe UI', 14, [System.Drawing.FontStyle]::Bold)
$i = 0
foreach ($f in $files) {
    $img = [System.Drawing.Image]::FromFile($f.FullName)
    $x = ($i % $cols) * $Cell; $y = [math]::Floor($i / $cols) * $Cell
    $g.DrawImage($img, $x, $y, $Cell, $Cell)
    $g.DrawString(($f.BaseName -replace "_hero_$Tag", ''), $font, [System.Drawing.Brushes]::White, $x + 8, $y + 6)
    $img.Dispose(); $i++
}
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Jpeg)
$g.Dispose(); $bmp.Dispose()
"saved $Out"

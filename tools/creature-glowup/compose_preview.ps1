# A preview sheet for a game-ready creature: a title, a row (or rows) of big renders with labels, and optionally a
# "phone strip": one render shrunk to guest size (96, 64 and 36 px tall) on the cinema carpet and on a seat.
#   .\compose_preview.ps1 -Files a.png,b.png -Labels "A","B" -Out sheet.jpg -Title "..." [-Cols 4] [-Cell 360]
#                         [-Small guest.png] [-Bg "#5A7FB0"]
param([string[]]$Files, [string[]]$Labels = @(), [string]$Out, [string]$Title = "", [int]$Cols = 4, [int]$Cell = 360,
      [string]$Small = "", [string]$Bg = "#5A7FB0")
Add-Type -AssemblyName System.Drawing
function Get-Col([string]$hex) { $h = $hex.TrimStart('#'); [System.Drawing.Color]::FromArgb(255, [Convert]::ToInt32($h.Substring(0, 2), 16), [Convert]::ToInt32($h.Substring(2, 2), 16), [Convert]::ToInt32($h.Substring(4, 2), 16)) }
function Get-Fit($im, [int]$box) { $s = [Math]::Min($box / $im.Width, $box / $im.Height); @([int]($im.Width * $s), [int]($im.Height * $s)) }
$n = $Files.Count
$rows = [int][Math]::Ceiling($n / $Cols)
$titleH = if ($Title) { 40 } else { 0 }
$labH = 24
$stripH = if ($Small) { 150 } else { 0 }
$W = [int]($Cols * $Cell)
$H = [int]($titleH + $rows * ($Cell + $labH) + $stripH)
$bmp = New-Object System.Drawing.Bitmap $W, $H
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.InterpolationMode = 'HighQualityBicubic'; $g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'AntiAliasGridFit'
$g.Clear((Get-Col $Bg))
$white = New-Object System.Drawing.SolidBrush((Get-Col '#FFFFFF'))
$fT = New-Object System.Drawing.Font('Arial', 15, [System.Drawing.FontStyle]::Bold)
$fL = New-Object System.Drawing.Font('Arial', 11)
if ($Title) {
    $g.FillRectangle((New-Object System.Drawing.SolidBrush((Get-Col '#1E2533'))), 0, 0, $W, $titleH)
    $g.DrawString($Title, $fT, $white, 10, 9)
}
for ($i = 0; $i -lt $n; $i++) {
    $cx = ($i % $Cols) * $Cell; $cy = $titleH + [int][Math]::Floor($i / $Cols) * ($Cell + $labH)
    if (Test-Path $Files[$i]) {
        $im = [System.Drawing.Image]::FromFile($Files[$i])
        $dw, $dh = Get-Fit $im $Cell
        $g.DrawImage($im, [int]($cx + ($Cell - $dw) / 2), [int]($cy + ($Cell - $dh) / 2), $dw, $dh)
        $im.Dispose()
    }
    $lab = if ($Labels.Count -gt $i) { $Labels[$i] } else { [IO.Path]::GetFileNameWithoutExtension($Files[$i]) }
    $g.DrawString($lab, $fL, $white, $cx + 8, $cy + $Cell + 3)
}
if ($Small -and (Test-Path $Small)) {
    $y0 = $titleH + $rows * ($Cell + $labH)
    $g.FillRectangle((New-Object System.Drawing.SolidBrush((Get-Col '#1E2533'))), 0, $y0, $W, $stripH)
    $g.DrawString("Guest size on a phone (96, 64 and 36 px tall): on the carpet, then on a seat", $fL, $white, 10, $y0 + 4)
    $im = [System.Drawing.Image]::FromFile($Small)
    # crop to the creature's bounding box so the sizes are the creature's own height (the shadow catcher's shadow is
    # see-through black: left out)
    $bm2 = New-Object System.Drawing.Bitmap $im
    $minX = $bm2.Width; $minY = $bm2.Height; $maxX = 0; $maxY = 0
    for ($yy = 0; $yy -lt $bm2.Height; $yy += 2) { for ($xx = 0; $xx -lt $bm2.Width; $xx += 2) {
        $p = $bm2.GetPixel($xx, $yy)
        if ($p.A -gt 120 -and ($p.R + $p.G + $p.B) -gt 40) { if ($xx -lt $minX) { $minX = $xx }; if ($xx -gt $maxX) { $maxX = $xx }; if ($yy -lt $minY) { $minY = $yy }; if ($yy -gt $maxY) { $maxY = $yy } } } }
    if ($maxX -le $minX) { $minX = 0; $minY = 0; $maxX = $bm2.Width - 1; $maxY = $bm2.Height - 1 }
    $src = New-Object System.Drawing.Rectangle $minX, $minY, ($maxX - $minX + 1), ($maxY - $minY + 1)
    $x = 10
    foreach ($bg in @('#241820', '#8E1F2F')) {
        foreach ($hgt in @(96, 64, 36)) {
            $wd = [int]($src.Width * $hgt / $src.Height)
            $pw = $wd + 24; $ph = 112
            $g.FillRectangle((New-Object System.Drawing.SolidBrush((Get-Col $bg))), $x, $y0 + 28, $pw, $ph)
            $g.DrawImage($bm2, (New-Object System.Drawing.Rectangle ($x + 12), ($y0 + 28 + $ph - 8 - $hgt), $wd, $hgt), $src, [System.Drawing.GraphicsUnit]::Pixel)
            $x += $pw + 10
        }
        $x += 20
    }
    $bm2.Dispose(); $im.Dispose()
}
$enc = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
$ps = New-Object System.Drawing.Imaging.EncoderParameters 1
$ps.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter([System.Drawing.Imaging.Encoder]::Quality, [long]90)
$bmp.Save($Out, $enc, $ps); $g.Dispose(); $bmp.Dispose()
"sheet $Out ($W x $H)"

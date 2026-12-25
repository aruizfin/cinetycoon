# Readability sheet: each creature's game-pose views (front 3/4, back 3/4, side from above) at card-ish size and at
# phone guest sizes, on a dark carpet and a red seat colour. System.Drawing only.
#   .\compose_guestview.ps1 -Dir <guestview dir> -Ids A,B -Names "A name","B name" -Out <jpg>
param([string]$Dir, [string[]]$Ids, [string[]]$Names = @(), [string]$Out, [string]$Title = "How they read at guest size")
Add-Type -AssemblyName System.Drawing
function C([string]$hex) { $h = $hex.TrimStart('#'); [System.Drawing.Color]::FromArgb(255, [Convert]::ToInt32($h.Substring(0, 2), 16), [Convert]::ToInt32($h.Substring(2, 2), 16), [Convert]::ToInt32($h.Substring(4, 2), 16)) }
$views = @("front34", "back34", "side")
$cols = @(@{ px = 150; bg = '#241820'; lab = "big" }, @{ px = 64; bg = '#241820'; lab = "phone, carpet" }, @{ px = 64; bg = '#8E1F2F'; lab = "phone, seat" }, @{ px = 36; bg = '#241820'; lab = "far" })
$gap = 10; $labW = 230; $headH = 70; $rowH = 150 + 2 * $gap
$W = [int]($labW + ($cols | ForEach-Object { 3 * $_.px + 2 * 4 + 3 * $gap } | Measure-Object -Sum).Sum)
$H = [int]($headH + 30 + $Ids.Count * $rowH)
$bmp = New-Object System.Drawing.Bitmap $W, $H
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.InterpolationMode = 'HighQualityBicubic'; $g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'AntiAliasGridFit'
$g.Clear((C '#120C14'))
$fT = New-Object System.Drawing.Font('Arial Black', 22); $fN = New-Object System.Drawing.Font('Arial Black', 13); $fS = New-Object System.Drawing.Font('Arial', 10)
$white = New-Object System.Drawing.SolidBrush((C '#FFFFFF')); $grey = New-Object System.Drawing.SolidBrush((C '#B8AFC0'))
$g.DrawString($Title, $fT, $white, 16, 14)
$x = $labW
foreach ($c in $cols) { $g.DrawString($c.lab + " (" + $c.px + " px)", $fS, $grey, $x, $headH + 8); $x += 3 * $c.px + 2 * 4 + 3 * $gap }
for ($i = 0; $i -lt $Ids.Count; $i++) {
    $y0 = $headH + 30 + $i * $rowH
    $nm = if ($Names.Count -gt $i) { $Names[$i] } else { $Ids[$i] }
    $g.DrawString($nm, $fN, $white, 14, $y0 + 60)
    $x = $labW
    foreach ($c in $cols) {
        foreach ($v in $views) {
            $yy = $y0 + $gap + (150 - $c.px) / 2
            $g.FillRectangle((New-Object System.Drawing.SolidBrush((C $c.bg))), $x, $yy, $c.px, $c.px)
            $f = Join-Path $Dir ("{0}_{1}.png" -f $Ids[$i], $v)
            if (Test-Path $f) { $im = [System.Drawing.Image]::FromFile($f); $g.DrawImage($im, $x, $yy, $c.px, $c.px); $im.Dispose() }
            $x += $c.px + 4
        }
        $x += 3 * $gap - 4
    }
}
$enc = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
$ps = New-Object System.Drawing.Imaging.EncoderParameters 1
$ps.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter([System.Drawing.Imaging.Encoder]::Quality, [long]92)
$bmp.Save($Out, $enc, $ps); $g.Dispose(); $bmp.Dispose()
"sheet $Out ($W x $H)"

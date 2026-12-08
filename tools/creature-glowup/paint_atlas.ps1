# Paints the 1024 x 1024 texture atlas of the game-ready Pellicano from pellicano_atlas.json.
# Windows PowerShell 5.1 + System.Drawing. Usage:
#   & .\paint_atlas.ps1 -Layout .\pellicano_atlas.json -Out ..\gameready\v01\Pellicano_Atlas_v01.png
param(
    [Parameter(Mandatory = $true)][string]$Layout,
    [Parameter(Mandatory = $true)][string]$Out
)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

$L = Get-Content -Raw -Encoding UTF8 $Layout | ConvertFrom-Json
$S = [int]$L.size

function Get-Col([string]$hex, [int]$alpha = 255) {
    $h = $hex.TrimStart('#')
    return [System.Drawing.Color]::FromArgb($alpha, [Convert]::ToInt32($h.Substring(0, 2), 16),
        [Convert]::ToInt32($h.Substring(2, 2), 16), [Convert]::ToInt32($h.Substring(4, 2), 16))
}
function Get-Ramp($stops, [double]$f) {
    # linear blend between sorted [pos, hex] stops, in sRGB
    $n = $stops.Count
    if ($f -le [double]$stops[0][0]) { return (Get-Col $stops[0][1]) }
    if ($f -ge [double]$stops[$n - 1][0]) { return (Get-Col $stops[$n - 1][1]) }
    for ($k = 0; $k -lt $n - 1; $k++) {
        $p0 = [double]$stops[$k][0]; $p1 = [double]$stops[$k + 1][0]
        if ($f -ge $p0 -and $f -le $p1) {
            $t = ($f - $p0) / [math]::Max(1e-6, ($p1 - $p0))
            $a = Get-Col $stops[$k][1]; $b = Get-Col $stops[$k + 1][1]
            return [System.Drawing.Color]::FromArgb(255, [int]($a.R + ($b.R - $a.R) * $t), [int]($a.G + ($b.G - $a.G) * $t), [int]($a.B + ($b.B - $a.B) * $t))
        }
    }
    return (Get-Col $stops[$n - 1][1])
}

$bmp = New-Object System.Drawing.Bitmap($S, $S, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
$g.Clear((Get-Col "#808080"))

# 1) solid colour swatches
$sw = $L.swatch
for ($i = 0; $i -lt $L.colors.Count; $i++) {
    $cx = [int]$sw.x + ($i % [int]$sw.cols) * [int]$sw.cell
    $cy = [int]$sw.y + [math]::Floor($i / [int]$sw.cols) * [int]$sw.cell
    $br = New-Object System.Drawing.SolidBrush (Get-Col $L.colors[$i])
    $g.FillRectangle($br, $cx, $cy, [int]$sw.cell, [int]$sw.cell)
    $br.Dispose()
}

# 2) vertical gradient strips (factor 0 at the bottom of the strip, 1 at the top)
$st = $L.strips
$m = [int]$st.margin
for ($k = 0; $k -lt $st.list.Count; $k++) {
    $x = [int]$st.x + $k * [int]$st.w
    for ($r = 0; $r -lt [int]$st.h; $r++) {
        $f = 1.0 - ($r - $m) / ([double]$st.h - 1 - 2 * $m)
        $f = [math]::Min(1.0, [math]::Max(0.0, $f))
        $br = New-Object System.Drawing.SolidBrush (Get-Ramp $st.list[$k].stops $f)
        $g.FillRectangle($br, $x, [int]$st.y + $r, [int]$st.w, 1)
        $br.Dispose()
    }
}

# 3) clapper stripes: diagonal black / chalk bands
$cl = $L.stripes
$rect = New-Object System.Drawing.Rectangle([int]$cl.x, [int]$cl.y, [int]$cl.w, [int]$cl.h)
$g.SetClip($rect)
$brB = New-Object System.Drawing.SolidBrush (Get-Col $cl.b)
$brA = New-Object System.Drawing.SolidBrush (Get-Col $cl.a)
$g.FillRectangle($brB, $rect)
$P = [double]$cl.period
$t0 = [double]($cl.x + $cl.y) - 2 * $P
$tEnd = [double]($cl.x + $cl.w + $cl.y + $cl.h) + 2 * $P
while ($t0 -lt $tEnd) {
    $pts = [System.Drawing.PointF[]]@(
        (New-Object System.Drawing.PointF([single]($t0 + 3000), [single](-3000))),
        (New-Object System.Drawing.PointF([single]($t0 + $P / 2 + 3000), [single](-3000))),
        (New-Object System.Drawing.PointF([single]($t0 + $P / 2 - 3000), [single](3000))),
        (New-Object System.Drawing.PointF([single]($t0 - 3000), [single](3000))))
    $g.FillPolygon($brA, $pts)
    $t0 += $P
}
$g.ResetClip()
$brA.Dispose(); $brB.Dispose()

# 4) slate: chalk text on the black board (both side faces use it; the -X side mirrors the UVs)
$sl = $L.slate
$rect = New-Object System.Drawing.Rectangle([int]$sl.x, [int]$sl.y, [int]$sl.w, [int]$sl.h)
$g.SetClip($rect)
$br = New-Object System.Drawing.SolidBrush (Get-Col $sl.bg)
$g.FillRectangle($br, $rect); $br.Dispose()
$rnd = New-Object System.Random 15
$dust = New-Object System.Drawing.SolidBrush (Get-Col $sl.chalk 22)
for ($i = 0; $i -lt 420; $i++) {
    $d = 1 + $rnd.Next(3)
    $g.FillEllipse($dust, [int]$sl.x + $rnd.Next([int]$sl.w), [int]$sl.y + $rnd.Next([int]$sl.h), $d, $d)
}
$dust.Dispose()
$pen = New-Object System.Drawing.Pen((Get-Col $sl.chalk 120), 3)
$g.DrawRectangle($pen, [int]$sl.x + 10, [int]$sl.y + 10, [int]$sl.w - 20, [int]$sl.h - 20)
$g.DrawLine($pen, [int]$sl.x + 26, [int]$sl.y + [int]($sl.h * 0.69), [int]$sl.x + [int]$sl.w - 26, [int]$sl.y + [int]($sl.h * 0.69))
$pen.Dispose()
$chalk = New-Object System.Drawing.SolidBrush (Get-Col $sl.chalk)
$fmt = New-Object System.Drawing.StringFormat
$fmt.Alignment = [System.Drawing.StringAlignment]::Center
$fmt.LineAlignment = [System.Drawing.StringAlignment]::Center
$fBig = New-Object System.Drawing.Font($sl.font, [single]70, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
$fSmall = New-Object System.Drawing.Font($sl.font, [single]24, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
$rBig = New-Object System.Drawing.RectangleF([single]$sl.x, [single]($sl.y + 8), [single]$sl.w, [single]($sl.h * 0.62))
$rSmall = New-Object System.Drawing.RectangleF([single]$sl.x, [single]($sl.y + $sl.h * 0.69), [single]$sl.w, [single]($sl.h * 0.27))
$g.DrawString($sl.big, $fBig, $chalk, $rBig, $fmt)
$g.DrawString($sl.small, $fSmall, $chalk, $rSmall, $fmt)
$fBig.Dispose(); $fSmall.Dispose(); $chalk.Dispose()
$g.ResetClip()

# 5) eye (left eye; the right eye mirrors the UVs): white, pupil, shines, grumpy upper lid, outline
$e = $L.eye
$ex = [double]$e.x; $ey = [double]$e.y; $ew = [double]$e.w; $eh = [double]$e.h
function Add-Disc($brush, $uvr) {
    $cx = $ex + [double]$uvr[0] * $ew; $cy = $ey + (1.0 - [double]$uvr[1]) * $eh; $rr = [double]$uvr[2] * $ew
    $g.FillEllipse($brush, [single]($cx - $rr), [single]($cy - $rr), [single](2 * $rr), [single](2 * $rr))
}
$rect = New-Object System.Drawing.Rectangle([int]$ex, [int]$ey, [int]$ew, [int]$eh)
$g.SetClip($rect)
$br = New-Object System.Drawing.SolidBrush (Get-Col "#FFFFFF"); $g.FillRectangle($br, $rect)
$pb = New-Object System.Drawing.SolidBrush (Get-Col $L.colors[13])
Add-Disc $pb $e.pupil
Add-Disc $br $e.shine1
Add-Disc $br $e.shine2
$pb.Dispose(); $br.Dispose()
$yIn = $ey + (1.0 - [double]$e.lid_inner) * $eh
$yOut = $ey + (1.0 - [double]$e.lid_outer) * $eh
$lid = [System.Drawing.PointF[]]@(
    (New-Object System.Drawing.PointF([single]$ex, [single]($ey - 2))),
    (New-Object System.Drawing.PointF([single]($ex + $ew), [single]($ey - 2))),
    (New-Object System.Drawing.PointF([single]($ex + $ew), [single]$yOut)),
    (New-Object System.Drawing.PointF([single]$ex, [single]$yIn)))
$br = New-Object System.Drawing.SolidBrush (Get-Col $e.lid); $g.FillPolygon($br, $lid); $br.Dispose()
$pen = New-Object System.Drawing.Pen((Get-Col $e.line), 9)
$pen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round; $pen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
$g.DrawLine($pen, [single]$ex, [single]$yIn, [single]($ex + $ew), [single]$yOut); $pen.Dispose()
$pen = New-Object System.Drawing.Pen((Get-Col $e.ring), 7)
$g.DrawEllipse($pen, [single]($ex + 4), [single]($ey + 4), [single]($ew - 8), [single]($eh - 8)); $pen.Dispose()
$g.ResetClip()

# 6) medallion: gold film reel (rim, face, three holes and a hub)
$md = $L.medal
$mx = [double]$md.x; $my = [double]$md.y; $mw = [double]$md.w
$br = New-Object System.Drawing.SolidBrush (Get-Col "#C99A1A"); $g.FillRectangle($br, [int]$mx, [int]$my, [int]$mw, [int]$mw)
$gb = New-Object System.Drawing.SolidBrush (Get-Col "#FFC828")
$g.FillEllipse($gb, [single]($mx + 11), [single]($my + 11), [single]($mw - 22), [single]($mw - 22))
$hb = New-Object System.Drawing.SolidBrush (Get-Col "#1C1C21")
$cx = $mx + $mw / 2; $cy = $my + $mw / 2
foreach ($a in 90, 210, 330) {
    $hx = $cx + 30 * [math]::Cos($a * [math]::PI / 180); $hy = $cy - 30 * [math]::Sin($a * [math]::PI / 180)
    $g.FillEllipse($hb, [single]($hx - 13), [single]($hy - 13), [single]26, [single]26)
}
$g.FillEllipse($br, [single]($cx - 7), [single]($cy - 7), [single]14, [single]14)
$br.Dispose(); $gb.Dispose(); $hb.Dispose()

$g.Dispose()
$dir = Split-Path -Parent $Out
if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force $dir | Out-Null }
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
"atlas written: $Out"

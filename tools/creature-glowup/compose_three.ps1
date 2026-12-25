# Three-way comparison sheets for a rebuild pass (System.Drawing, no installs): one row per creature with its current
# card (p9), its livelier card (p10) and the rebuilt card (-Tag), each on the rarity backdrop, with an honest score.
#   .\compose_three.ps1 -Tag p12 -Ids TonfTonfScarabeo,RonfRonfBradipo -Scores "TonfTonfScarabeo:6:7,RonfRonfBradipo:6.5:7" `
#       -Title "Rebuilt Rares (1 of 3)" -Out ..\renders\p12\ba\Rebuilt_Rares_current_livelier_rebuilt_1.jpg
# Scores are "Id:current:livelier:rebuilt" or "Id:livelier:rebuilt" (out of 10); each shows on its own card and in
# the name strip. Missing renders leave their cell empty with a note.
param([string]$Tag = "p12", [string[]]$Ids = @(), [string]$Scores = "", [string]$Title = "", [string]$Out = "", [string]$Root = "",
      [string]$Current = "p9", [string]$Livelier = "p10", [int]$Cell = 480)
Add-Type -AssemblyName System.Drawing
if (-not $Root) { $Root = Split-Path -Parent $PSScriptRoot }
$texts = Get-Content -Raw -Encoding UTF8 (Join-Path $PSScriptRoot "cards_text.json") | ConvertFrom-Json
if (-not $Out) { $Out = Join-Path $Root "renders\$Tag\ba\Rebuilt_current_livelier_rebuilt.jpg" }
New-Item -ItemType Directory -Force (Split-Path -Parent $Out) | Out-Null
$sc = @{}
foreach ($e in ($Scores -split ',')) {
    $p = $e.Trim() -split ':'
    if ($p.Count -ge 4) { $sc[$p[0]] = @($p[1], $p[2], $p[3]) }
    elseif ($p.Count -ge 3) { $sc[$p[0]] = @("", $p[1], $p[2]) }
}

function C([string]$hex, [int]$a = 255) {
    $h = $hex.TrimStart('#')
    [System.Drawing.Color]::FromArgb($a, [Convert]::ToInt32($h.Substring(0, 2), 16), [Convert]::ToInt32($h.Substring(2, 2), 16), [Convert]::ToInt32($h.Substring(4, 2), 16))
}
$RAR = @{
    RARE      = @{ c1 = '#8AD6FF'; c2 = '#1B3C94'; pill = '#2F8BFF' }
    EPIC      = @{ c1 = '#E6BDFF'; c2 = '#36106A'; pill = '#9B4DFF' }
    LEGENDARY = @{ c1 = '#FFF2B0'; c2 = '#B35400'; pill = '#FFB000' }
}
$fmtL = New-Object System.Drawing.StringFormat; $fmtL.Alignment = 'Near'; $fmtL.LineAlignment = 'Center'
$fmtC = New-Object System.Drawing.StringFormat; $fmtC.Alignment = 'Center'; $fmtC.LineAlignment = 'Center'

function Text-Outlined($g, [string]$s, [string]$font, [float]$size, [System.Drawing.RectangleF]$rect, $fill, $line, [float]$lw, $fmt) {
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $path.AddString($s, (New-Object System.Drawing.FontFamily($font)), 0, $size, $rect, $fmt)
    if ($lw -gt 0) {
        $pen = New-Object System.Drawing.Pen($line, $lw); $pen.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
        $g.DrawPath($pen, $path); $pen.Dispose()
    }
    $b = New-Object System.Drawing.SolidBrush($fill); $g.FillPath($b, $path); $b.Dispose(); $path.Dispose()
}
function RoundRect([float]$x, [float]$y, [float]$w, [float]$h, [float]$r) {
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath
    $p.AddArc($x, $y, 2 * $r, 2 * $r, 180, 90); $p.AddArc($x + $w - 2 * $r, $y, 2 * $r, 2 * $r, 270, 90)
    $p.AddArc($x + $w - 2 * $r, $y + $h - 2 * $r, 2 * $r, 2 * $r, 0, 90); $p.AddArc($x, $y + $h - 2 * $r, 2 * $r, 2 * $r, 90, 90)
    $p.CloseFigure(); return $p
}
function Backdrop($g, [int]$x, [int]$y, [int]$w, [int]$h, $rr) {
    $ep = New-Object System.Drawing.Drawing2D.GraphicsPath
    $ep.AddEllipse(($x - 0.6 * $w), ($y - 0.35 * $h), (2.2 * $w), (1.7 * $h))
    $pgb = New-Object System.Drawing.Drawing2D.PathGradientBrush($ep)
    $pgb.CenterPoint = New-Object System.Drawing.PointF(($x + $w / 2), ($y + 0.45 * $h))
    $pgb.CenterColor = (C $rr.c1); $pgb.SurroundColors = [System.Drawing.Color[]]@((C $rr.c2))
    $g.FillRectangle($pgb, $x, $y, $w, $h); $pgb.Dispose(); $ep.Dispose()
}

$headH = if ($Title) { 96 } else { 0 }
$stripH = 58
$rowH = $stripH + $Cell + 12
$W = 3 * $Cell + 4 * 12
$H = $headH + $Ids.Count * $rowH + 12
$bmp = New-Object System.Drawing.Bitmap $W, $H
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = 'AntiAlias'; $g.InterpolationMode = 'HighQualityBicubic'; $g.TextRenderingHint = 'AntiAliasGridFit'; $g.PixelOffsetMode = 'HighQuality'
$g.Clear((C '#0E0A24'))
if ($Title) {
    Text-Outlined $g $Title 'Arial Black' 40 (New-Object System.Drawing.RectangleF(0, 10, $W, 80)) (C '#FFFFFF') (C '#000000') 0 $fmtC
}
$cols = @(@($Current, "current"), @($Livelier, "livelier"), @($Tag, "rebuilt"))
for ($i = 0; $i -lt $Ids.Count; $i++) {
    $id = $Ids[$i]
    $tx = $texts.$id
    $rr = if ($tx -and $RAR.ContainsKey([string]$tx.rarity)) { $RAR[[string]$tx.rarity] } else { $RAR.RARE }
    $nm = if ($tx) { [string]$tx.name } else { $id }
    $y0 = $headH + $i * $rowH
    $strip = RoundRect 12 ($y0 + 6) ($W - 24) ($stripH - 10) 22
    $g.FillPath((New-Object System.Drawing.SolidBrush((C '#100B24' 230))), $strip)
    $s = $sc[$id]
    $score = if ($s) { "     " + (@($s | Where-Object { $_ }) -join "  >  ") + "  out of 10" } else { "" }
    Text-Outlined $g ($nm + $score) 'Arial Black' 24 (New-Object System.Drawing.RectangleF(30, ($y0 + 6), ($W - 60), ($stripH - 10))) (C '#FFFFFF') (C $rr.pill) 5 $fmtL
    for ($k = 0; $k -lt 3; $k++) {
        $x0 = 12 + $k * ($Cell + 12)
        $yy = $y0 + $stripH
        Backdrop $g $x0 $yy $Cell $Cell $rr
        $f = Join-Path $Root ("renders\{0}\{1}_hero_{0}.png" -f $cols[$k][0], $id)
        if (Test-Path $f) {
            $im = [System.Drawing.Image]::FromFile($f); $g.DrawImage($im, $x0, $yy, $Cell, $Cell); $im.Dispose()
        } else {
            Text-Outlined $g "(no render)" 'Arial' 22 (New-Object System.Drawing.RectangleF($x0, $yy, $Cell, $Cell)) (C '#FFFFFF') (C '#000000') 0 $fmtC
        }
        $lab = $cols[$k][1] + " (" + $cols[$k][0] + ")"
        $lw = 26 + 14 * $lab.Length
        $pill = RoundRect ($x0 + 10) ($yy + 10) $lw 40 20
        $col = if ($k -eq 2) { '#E8213C' } else { '#1C1C21' }
        $g.FillPath((New-Object System.Drawing.SolidBrush((C $col 225))), $pill)
        Text-Outlined $g $lab 'Arial Black' 18 (New-Object System.Drawing.RectangleF(($x0 + 10), ($yy + 10), $lw, 40)) (C '#FFFFFF') (C '#000000') 0 $fmtC
        if ($s -and $s[$k]) {   # the card's own score, bottom right
            $st = [string]$s[$k] + "/10"
            $sw = 30 + 17 * $st.Length
            $sp = RoundRect ($x0 + $Cell - 10 - $sw) ($yy + $Cell - 54) $sw 44 22
            $g.FillPath((New-Object System.Drawing.SolidBrush((C $col 225))), $sp)
            Text-Outlined $g $st 'Arial Black' 21 (New-Object System.Drawing.RectangleF(($x0 + $Cell - 10 - $sw), ($yy + $Cell - 54), $sw, 44)) (C '#FFFFFF') (C '#000000') 0 $fmtC
        }
    }
}
$enc = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
$ps = New-Object System.Drawing.Imaging.EncoderParameters 1
$ps.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter([System.Drawing.Imaging.Encoder]::Quality, [long]88)
$bmp.Save($Out, $enc, $ps)
$g.Dispose(); $bmp.Dispose()
"sheet $Out ($W x $H)"

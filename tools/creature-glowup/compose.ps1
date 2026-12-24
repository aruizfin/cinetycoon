# Builds the shareable images from the Blender renders (System.Drawing, no installs):
#   cards\<Id>_card_<tag>.jpg   rarity-reveal style card with a BEFORE inset
#   LINEUP_<tag>.jpg            all creatures to scale next to a 5-stud avatar, with labels
#   BEFORE_AFTER_LINEUP_<tag>.jpg  old PR #35 lineup above the new one
# Texts come from cards_text.json (UTF-8) so accents like BÈÈ / TADÀ survive Windows PowerShell 5.1.
param([string]$Tag = "p2", [string]$PassLabel = "glow-up pass 2", [string]$Root = "", [switch]$NoBeforeAfter)
Add-Type -AssemblyName System.Drawing
if (-not $Root) { $Root = Split-Path -Parent $PSScriptRoot }
$RenderDir = Join-Path $Root "renders\$Tag"
$out = Join-Path $Root "renders\$Tag\cards"
New-Item -ItemType Directory -Force $out | Out-Null
$texts = Get-Content -Raw -Encoding UTF8 (Join-Path $PSScriptRoot "cards_text.json") | ConvertFrom-Json

function C([string]$hex, [int]$a = 255) {
    $h = $hex.TrimStart('#')
    [System.Drawing.Color]::FromArgb($a, [Convert]::ToInt32($h.Substring(0, 2), 16), [Convert]::ToInt32($h.Substring(2, 2), 16), [Convert]::ToInt32($h.Substring(4, 2), 16))
}
$RAR = @{
    RARE      = @{ c1 = '#8AD6FF'; c2 = '#1B3C94'; pill = '#2F8BFF'; stars = 2; label = 'RARE' }
    EPIC      = @{ c1 = '#E6BDFF'; c2 = '#36106A'; pill = '#9B4DFF'; stars = 3; label = 'EPIC' }
    LEGENDARY = @{ c1 = '#FFF2B0'; c2 = '#B35400'; pill = '#FFB000'; stars = 4; label = 'LEGENDARY' }
    COMMON    = @{ c1 = '#D9DCE6'; c2 = '#555B70'; pill = '#8A90A6'; stars = 1; label = 'COMMON' }
}
$fmtC = New-Object System.Drawing.StringFormat; $fmtC.Alignment = 'Center'; $fmtC.LineAlignment = 'Center'
$fmtL = New-Object System.Drawing.StringFormat; $fmtL.Alignment = 'Near'; $fmtL.LineAlignment = 'Near'

function Text-Outlined($g, [string]$s, [string]$font, [float]$size, [System.Drawing.RectangleF]$rect, $fillColor, $lineColor, [float]$lw, $fmt = $fmtC) {
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $ff = New-Object System.Drawing.FontFamily($font)
    $path.AddString($s, $ff, 0, $size, $rect, $fmt)
    if ($lw -gt 0) {
        $pen = New-Object System.Drawing.Pen($lineColor, $lw)
        $pen.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
        $g.DrawPath($pen, $path); $pen.Dispose()
    }
    $b = New-Object System.Drawing.SolidBrush($fillColor)
    $g.FillPath($b, $path); $b.Dispose(); $path.Dispose()
}
function RoundRect([float]$x, [float]$y, [float]$w, [float]$h, [float]$r) {
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath
    $p.AddArc($x, $y, 2 * $r, 2 * $r, 180, 90); $p.AddArc($x + $w - 2 * $r, $y, 2 * $r, 2 * $r, 270, 90)
    $p.AddArc($x + $w - 2 * $r, $y + $h - 2 * $r, 2 * $r, 2 * $r, 0, 90); $p.AddArc($x, $y + $h - 2 * $r, 2 * $r, 2 * $r, 90, 90)
    $p.CloseFigure(); return $p
}
function Burst($g, [float]$cx, [float]$cy, [float]$r1, [float]$r2, [int]$n, $fill, $line) {
    $pts = New-Object 'System.Collections.Generic.List[System.Drawing.PointF]'
    for ($i = 0; $i -lt 2 * $n; $i++) {
        $a = [math]::PI * $i / $n - [math]::PI / 2
        $rr = if ($i % 2 -eq 0) { $r1 } else { $r2 }
        $pts.Add((New-Object System.Drawing.PointF(($cx + $rr * [math]::Cos($a)), ($cy + $rr * [math]::Sin($a)))))
    }
    $arr = $pts.ToArray()
    $b = New-Object System.Drawing.SolidBrush($fill); $g.FillPolygon($b, $arr); $b.Dispose()
    $pen = New-Object System.Drawing.Pen($line, 7); $pen.LineJoin = 'Round'; $g.DrawPolygon($pen, $arr); $pen.Dispose()
}
function New-Canvas([int]$w, [int]$h) {
    $bmp = New-Object System.Drawing.Bitmap $w, $h
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'; $g.InterpolationMode = 'HighQualityBicubic'; $g.TextRenderingHint = 'AntiAliasGridFit'; $g.PixelOffsetMode = 'HighQuality'
    return @($bmp, $g)
}
function Save-Jpg($bmp, [string]$path, [int]$q = 92) {
    $enc = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
    $ps = New-Object System.Drawing.Imaging.EncoderParameters 1
    $ps.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter([System.Drawing.Imaging.Encoder]::Quality, [long]$q)
    $bmp.Save($path, $enc, $ps)
}

# ------------------------------------------------------------------ cards
foreach ($prop in $texts.PSObject.Properties) {
    $id = $prop.Name; $t = $prop.Value; $r = $RAR[$t.rarity]
    $hero = Join-Path $RenderDir "${id}_hero_$Tag.png"
    if (-not (Test-Path $hero)) { continue }
    $W = 1200; $H = 1600
    $bmp, $g = New-Canvas $W $H
    $g.Clear((C $r.c2))
    $ep = New-Object System.Drawing.Drawing2D.GraphicsPath
    $ep.AddEllipse(-700, -500, $W + 1400, $H + 900)
    $pgb = New-Object System.Drawing.Drawing2D.PathGradientBrush($ep)
    $pgb.CenterPoint = New-Object System.Drawing.PointF(600, 690)
    $pgb.CenterColor = (C $r.c1)
    $pgb.SurroundColors = [System.Drawing.Color[]]@((C $r.c2))
    $g.FillRectangle($pgb, 0, 0, $W, $H)
    $ray = New-Object System.Drawing.SolidBrush((C '#FFFFFF' 30))
    for ($a = 0; $a -lt 360; $a += 18) { $g.FillPie($ray, -1400, -710, 4000, 2800, $a, 9) }
    # rarity pill + stars
    $pill = RoundRect 380 46 440 92 46
    $g.FillPath((New-Object System.Drawing.SolidBrush((C $r.pill))), $pill)
    $g.DrawPath((New-Object System.Drawing.Pen((C '#FFFFFF'), 5)), $pill)
    Text-Outlined $g $r.label 'Arial Black' 46 (New-Object System.Drawing.RectangleF(380, 46, 440, 92)) (C '#FFFFFF') (C '#000000' 90) 6
    $stars = ([string][char]0x2605) * $r.stars
    Text-Outlined $g $stars 'Segoe UI Symbol' 44 (New-Object System.Drawing.RectangleF(380, 132, 440, 64)) (C '#FFE14D') (C '#5A3A00') 4
    # creature
    $img = [System.Drawing.Image]::FromFile($hero)
    $g.DrawImage($img, 20, 170, 1160, 1160); $img.Dispose()
    # gag burst
    $bx = if ($t.bubble -eq 'left') { 215 } else { 985 }
    Burst $g $bx 300 190 135 14 (C '#FFFFFF') (C '#1C1C21')
    $gs = if ($t.gag.Length -gt 7) { 42 } elseif ($t.gag.Length -gt 5) { 50 } else { 64 }
    if ($t.gag_size) { $gs = [int]$t.gag_size }   # optional per-card size for a gag of wide letters (AHAHAH!)
    Text-Outlined $g $t.gag 'Arial Black' $gs (New-Object System.Drawing.RectangleF(($bx - 160), 220, 320, 160)) (C '#E8213C') (C '#1C1C21') 0
    # BEFORE inset (old PR #35 render); wave-2 creatures have no "before", they get a NEW badge instead
    $bf = Join-Path $Root ("before\" + $t.before)
    if ((-not $t.before) -and $t.wave) {
        $ix = if ($t.bubble -eq 'left') { 925 } else { 35 }
        $badge = RoundRect $ix 1200 240 96 48
        $g.FillPath((New-Object System.Drawing.SolidBrush((C '#E8213C'))), $badge)
        $g.DrawPath((New-Object System.Drawing.Pen((C '#FFFFFF'), 6)), $badge)
        Text-Outlined $g 'NEW!' 'Arial Black' 44 (New-Object System.Drawing.RectangleF($ix, 1200, 240, 96)) (C '#FFFFFF') (C '#000000') 0
        Text-Outlined $g ("WAVE " + $t.wave) 'Arial Black' 22 (New-Object System.Drawing.RectangleF($ix, 1296, 240, 40)) (C '#FFFFFF') (C '#1C1C21') 5
    }
    elseif ($t.before -and (Test-Path $bf -PathType Leaf)) {
        $old = [System.Drawing.Image]::FromFile($bf)
        if ($old.Width -eq 2400) { $src = New-Object System.Drawing.Rectangle(60, 230, 940, 1110) } else { $src = New-Object System.Drawing.Rectangle(150, 60, 900, 1060) }
        $ix = if ($t.bubble -eq 'left') { 905 } else { 35 }
        $frame = RoundRect $ix 1040 260 300 24
        $g.FillPath((New-Object System.Drawing.SolidBrush((C '#14102A'))), $frame)
        $g.SetClip($frame)
        $g.DrawImage($old, (New-Object System.Drawing.Rectangle(($ix), 1040, 260, 300)), $src, [System.Drawing.GraphicsUnit]::Pixel)
        $g.ResetClip()
        $g.DrawPath((New-Object System.Drawing.Pen((C '#FFFFFF'), 5)), $frame)
        $beforeTag = RoundRect ($ix + 50) 1010 160 50 25
        $g.FillPath((New-Object System.Drawing.SolidBrush((C '#1C1C21'))), $beforeTag)
        Text-Outlined $g 'BEFORE' 'Arial Black' 26 (New-Object System.Drawing.RectangleF(($ix + 50), 1010, 160, 50)) (C '#FFFFFF') (C '#000000') 0
        $old.Dispose()
    }
    # name panel
    $panel = RoundRect 30 1350 1140 220 34
    $g.FillPath((New-Object System.Drawing.SolidBrush((C '#100B24' 215))), $panel)
    Text-Outlined $g $t.name 'Arial Black' 66 (New-Object System.Drawing.RectangleF(30, 1352, 1140, 100)) (C '#FFFFFF') (C $r.pill) 10
    $f = New-Object System.Drawing.Font('Segoe UI Semibold', 25)
    $g.DrawString($t.line, $f, (New-Object System.Drawing.SolidBrush((C '#E9E4FF'))), (New-Object System.Drawing.RectangleF(70, 1448, 1060, 110)), $fmtC)
    $fs = New-Object System.Drawing.Font('Segoe UI', 16)
    $g.DrawString("CONCEPT, $PassLabel, not in the game", $fs, (New-Object System.Drawing.SolidBrush((C '#FFFFFF' 150))), (New-Object System.Drawing.RectangleF(0, 1572, 1200, 26)), $fmtC)
    Save-Jpg $bmp (Join-Path $out "${id}_card_$Tag.jpg")
    $g.Dispose(); $bmp.Dispose()
    "card $id"
}

# ------------------------------------------------------------------ lineup
$lj = Join-Path $RenderDir "lineup_$Tag.json"
if (Test-Path $lj) {
    $L = Get-Content -Raw -Encoding UTF8 $lj | ConvertFrom-Json
    $rw = [int]$L.res[0]; $rh = [int]$L.res[1]
    $W = $rw; $H = $rh + 420
    $bmp, $g = New-Canvas $W $H
    $lg = New-Object System.Drawing.Drawing2D.LinearGradientBrush((New-Object System.Drawing.Point(0, 0)), (New-Object System.Drawing.Point(0, $H)), (C '#2E2266'), (C '#0E0A24'))
    $g.FillRectangle($lg, 0, 0, $W, $H)
    $stage = New-Object System.Drawing.SolidBrush((C '#4B3C8C' 150))
    $g.FillEllipse($stage, -200, (170 + 0.70 * $rh), $W + 400, 260)
    $spot = New-Object System.Drawing.SolidBrush((C '#FFFFFF' 14))
    foreach ($it in $L.items) { $x = $it.x * $rw; $g.FillEllipse($spot, $x - 260, 170 + $it.foot_y * $rh - 60, 520, 120) }
    $nConcepts = @($L.items).Count - 2   # minus the avatar and the MVP Pellicano
    Text-Outlined $g "Creature guests, $PassLabel`: the MVP Legendary and $nConcepts concepts, to scale" 'Arial Black' 64 (New-Object System.Drawing.RectangleF(70, 34, ($W - 140), 100)) (C '#FFFFFF') (C '#000000') 0 $fmtL
    $f2 = New-Object System.Drawing.Font('Segoe UI', 34)
    $g.DrawString('Grey figure = a blocky avatar, 5 studs tall. Every creature passes the size rules: tier height, at most 5.2 studs wide (seats are 4 apart, doors 6).', $f2, (New-Object System.Drawing.SolidBrush((C '#C9C0F2'))), 75, 125)
    $img = [System.Drawing.Image]::FromFile((Join-Path $RenderDir "LINEUP_$Tag.png"))
    $g.DrawImage($img, 0, 170, $rw, $rh); $img.Dispose()
    $fn = New-Object System.Drawing.Font('Segoe UI', 30, [System.Drawing.FontStyle]::Bold)
    $fr = New-Object System.Drawing.Font('Arial Black', 25)
    $fst = New-Object System.Drawing.Font('Segoe UI', 23)
    $names = @{}; foreach ($p in $texts.PSObject.Properties) { $names[$p.Name] = $p.Value.name }
    $xs = @($L.items | ForEach-Object { $_.x * $rw } | Sort-Object)
    foreach ($it in $L.items) {
        $x = $it.x * $rw; $y = 170 + $it.foot_y * $rh + 40
        $gap = 9999; foreach ($o in $xs) { $d = [math]::Abs($o - $x); if ($d -gt 1 -and $d -lt $gap) { $gap = $d } }
        $hw = [math]::Min(200, 0.47 * $gap)
        $nm = if ($names.ContainsKey($it.id)) { $names[$it.id] } else { 'Avatar (for scale)' }
        $rr = $RAR[$it.rarity]; if (-not $rr) { $rr = $RAR['COMMON'] }
        $g.DrawString($nm, $fn, [System.Drawing.Brushes]::White, (New-Object System.Drawing.RectangleF(($x - $hw), $y, (2 * $hw), 96)), $fmtC)
        $g.DrawString($rr.label, $fr, (New-Object System.Drawing.SolidBrush((C $rr.pill))), (New-Object System.Drawing.RectangleF(($x - 200), ($y + 96), 400, 46)), $fmtC)
        $st = "{0:N1} tall, {1:N1} wide" -f $it.stats.height, $it.stats.width
        $g.DrawString($st, $fst, (New-Object System.Drawing.SolidBrush((C '#A9A2D6'))), (New-Object System.Drawing.RectangleF(($x - 200), ($y + 140), 400, 40)), $fmtC)
    }
    Save-Jpg $bmp (Join-Path $RenderDir "LINEUP_${Tag}_labeled.jpg")
    "lineup"
    if ($NoBeforeAfter) { $g.Dispose(); $bmp.Dispose(); return }
    # before / after
    $old = [System.Drawing.Image]::FromFile((Join-Path $Root 'before\LINEUP.jpg'))
    $oh = [int]($old.Height * $W / $old.Width)
    $H2 = $oh + $H
    $bmp2, $g2 = New-Canvas $W $H2
    $g2.DrawImage($old, 0, 0, $W, $oh); $old.Dispose()
    $g2.DrawImage($bmp, 0, $oh, $W, $H)
    foreach ($pair in @(@('BEFORE (PR #35 blocky sheets)', ($oh - 150), '#1C1C21'), @("AFTER ($PassLabel)", ($H2 - 150), '#E8213C'))) {
        $tagp = RoundRect ($W - 1500) $pair[1] 1440 110 55
        $g2.FillPath((New-Object System.Drawing.SolidBrush((C $pair[2]))), $tagp)
        Text-Outlined $g2 $pair[0] 'Arial Black' 58 (New-Object System.Drawing.RectangleF(($W - 1500), $pair[1], 1440, 110)) (C '#FFFFFF') (C '#000000') 0
    }
    Save-Jpg $bmp2 (Join-Path $RenderDir "BEFORE_AFTER_LINEUP_$Tag.jpg") 88
    $g2.Dispose(); $bmp2.Dispose(); $g.Dispose(); $bmp.Dispose()
    "before/after"
}

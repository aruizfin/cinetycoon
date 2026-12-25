# Before/after pictures for the beauty pass (System.Drawing, no installs):
#   renders\<Tag>\ba\<Id>_ba_<Tag>.jpg      the creature's last earlier render next to the new one, same rarity backdrop
#   renders\<Tag>\ba\BA_<Group>_<Tag>.jpg   several of those pairs on one sheet (with -Group)
# "Before" is the newest earlier pass folder (renders\pN) that has <Id>_hero_pN.png.
# Usage: .\compose_beauty.ps1 -Tag p9 -Ids CiakCiakPellicano,MuahMuahStellina -Group Legendaries
param([string]$Tag = "p9", [string[]]$Ids = @(), [string]$Group = "", [string]$Root = "", [string]$PassLabel = "beauty pass")
Add-Type -AssemblyName System.Drawing
if (-not $Root) { $Root = Split-Path -Parent $PSScriptRoot }
$texts = Get-Content -Raw -Encoding UTF8 (Join-Path $PSScriptRoot "cards_text.json") | ConvertFrom-Json
$outDir = Join-Path $Root "renders\$Tag\ba"
New-Item -ItemType Directory -Force $outDir | Out-Null

function C([string]$hex, [int]$a = 255) {
    $h = $hex.TrimStart('#')
    [System.Drawing.Color]::FromArgb($a, [Convert]::ToInt32($h.Substring(0, 2), 16), [Convert]::ToInt32($h.Substring(2, 2), 16), [Convert]::ToInt32($h.Substring(4, 2), 16))
}
$RAR = @{
    RARE      = @{ c1 = '#8AD6FF'; c2 = '#1B3C94'; pill = '#2F8BFF'; label = 'RARE' }
    EPIC      = @{ c1 = '#E6BDFF'; c2 = '#36106A'; pill = '#9B4DFF'; label = 'EPIC' }
    LEGENDARY = @{ c1 = '#FFF2B0'; c2 = '#B35400'; pill = '#FFB000'; label = 'LEGENDARY' }
}
$fmtC = New-Object System.Drawing.StringFormat; $fmtC.Alignment = 'Center'; $fmtC.LineAlignment = 'Center'

function Text-Outlined($g, [string]$s, [string]$font, [float]$size, [System.Drawing.RectangleF]$rect, $fillColor, $lineColor, [float]$lw) {
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $ff = New-Object System.Drawing.FontFamily($font)
    $path.AddString($s, $ff, 0, $size, $rect, $fmtC)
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
function New-Canvas([int]$w, [int]$h) {
    $bmp = New-Object System.Drawing.Bitmap $w, $h
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'; $g.InterpolationMode = 'HighQualityBicubic'; $g.TextRenderingHint = 'AntiAliasGridFit'; $g.PixelOffsetMode = 'HighQuality'
    return @($bmp, $g)
}
function Save-Jpg($bmp, [string]$path, [int]$q = 90) {
    $enc = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
    $ps = New-Object System.Drawing.Imaging.EncoderParameters 1
    $ps.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter([System.Drawing.Imaging.Encoder]::Quality, [long]$q)
    $bmp.Save($path, $enc, $ps)
}
function Backdrop($g, [int]$x, [int]$y, [int]$w, [int]$h, $rr) {
    $ep = New-Object System.Drawing.Drawing2D.GraphicsPath
    $ep.AddEllipse(($x - 0.6 * $w), ($y - 0.35 * $h), (2.2 * $w), (1.7 * $h))
    $pgb = New-Object System.Drawing.Drawing2D.PathGradientBrush($ep)
    $pgb.CenterPoint = New-Object System.Drawing.PointF(($x + $w / 2), ($y + 0.45 * $h))
    $pgb.CenterColor = (C $rr.c1)
    $pgb.SurroundColors = [System.Drawing.Color[]]@((C $rr.c2))
    $g.FillRectangle($pgb, $x, $y, $w, $h)
    $pgb.Dispose(); $ep.Dispose()
}
function Find-Before([string]$id) {
    $passes = Get-ChildItem (Join-Path $Root "renders") -Directory | Where-Object { $_.Name -match '^p(\d+)$' -and $_.Name -ne $Tag } |
        Sort-Object { [int]($_.Name.Substring(1)) } -Descending
    foreach ($p in $passes) {
        $f = Join-Path $p.FullName ("{0}_hero_{1}.png" -f $id, $p.Name)
        if (Test-Path $f) { return @($f, $p.Name) }
    }
    return $null
}

$made = @()
foreach ($id in $Ids) {
    $tx = $texts.$id
    if (-not $tx) { "no text for $id"; continue }
    $rr = $RAR[$tx.rarity]
    $after = Join-Path $Root "renders\$Tag\${id}_hero_$Tag.png"
    $bf = Find-Before $id
    if (-not (Test-Path $after) -or -not $bf) { "missing render for $id"; continue }
    $PW = 2000; $PH = 1240
    $bmp, $g = New-Canvas $PW $PH
    $g.Clear((C '#0E0A24'))
    Backdrop $g 0 0 $PW $PH $rr
    $ray = New-Object System.Drawing.SolidBrush((C '#FFFFFF' 22))
    for ($a = 0; $a -lt 360; $a += 18) { $g.FillPie($ray, -1200, -900, 4400, 3000, $a, 9) }
    $ray.Dispose()
    # name strip
    $strip = RoundRect 40 22 1920 108 40
    $g.FillPath((New-Object System.Drawing.SolidBrush((C '#100B24' 205))), $strip)
    Text-Outlined $g $tx.name 'Arial Black' 58 (New-Object System.Drawing.RectangleF(40, 22, 1560, 108)) (C '#FFFFFF') (C $rr.pill) 9
    $pill = RoundRect 1590 42 340 68 34
    $g.FillPath((New-Object System.Drawing.SolidBrush((C $rr.pill))), $pill)
    Text-Outlined $g $rr.label 'Arial Black' 30 (New-Object System.Drawing.RectangleF(1590, 42, 340, 68)) (C '#FFFFFF') (C '#000000' 90) 4
    # the two renders
    $imgB = [System.Drawing.Image]::FromFile($bf[0]); $g.DrawImage($imgB, 20, 150, 960, 960); $imgB.Dispose()
    $imgA = [System.Drawing.Image]::FromFile($after); $g.DrawImage($imgA, 1020, 150, 960, 960); $imgA.Dispose()
    $pen = New-Object System.Drawing.Pen((C '#FFFFFF' 120), 4); $pen.DashStyle = 'Dash'
    $g.DrawLine($pen, 1000, 170, 1000, 1110); $pen.Dispose()
    $lb = RoundRect 290 1130 420 82 41
    $g.FillPath((New-Object System.Drawing.SolidBrush((C '#1C1C21'))), $lb)
    Text-Outlined $g ("BEFORE (pass " + $bf[1].Substring(1) + ")") 'Arial Black' 30 (New-Object System.Drawing.RectangleF(290, 1130, 420, 82)) (C '#FFFFFF') (C '#000000') 0
    $la = RoundRect 1250 1130 500 82 41
    $g.FillPath((New-Object System.Drawing.SolidBrush((C '#E8213C'))), $la)
    Text-Outlined $g ("AFTER (" + $PassLabel + ")") 'Arial Black' 30 (New-Object System.Drawing.RectangleF(1250, 1130, 500, 82)) (C '#FFFFFF') (C '#000000') 0
    $file = Join-Path $outDir "${id}_ba_$Tag.jpg"
    Save-Jpg $bmp $file
    $g.Dispose(); $bmp.Dispose()
    $made += $file
    "pair $id (before $($bf[1]))"
}

if ($Group -and $made.Count -gt 0) {
    $cols = if ($made.Count -ge 2) { 2 } else { 1 }
    $rows = [math]::Ceiling($made.Count / $cols)
    $cw = 1000; $ch = 620
    $SW = $cols * $cw; $SH = 120 + $rows * $ch
    $bmp, $g = New-Canvas $SW $SH
    $g.Clear((C '#0E0A24'))
    Text-Outlined $g ("Beauty pass: " + $Group + " (left: before, right: after)") 'Arial Black' 44 (New-Object System.Drawing.RectangleF(0, 20, $SW, 90)) (C '#FFFFFF') (C '#000000') 0
    for ($i = 0; $i -lt $made.Count; $i++) {
        $im = [System.Drawing.Image]::FromFile($made[$i])
        $x = ($i % $cols) * $cw; $y = 120 + [math]::Floor($i / $cols) * $ch
        $g.DrawImage($im, $x + 0, $y, $cw, $ch); $im.Dispose()
    }
    $sheet = Join-Path $outDir ("BA_{0}_{1}.jpg" -f $Group, $Tag)
    Save-Jpg $bmp $sheet 88
    $g.Dispose(); $bmp.Dispose()
    "sheet $sheet"
}

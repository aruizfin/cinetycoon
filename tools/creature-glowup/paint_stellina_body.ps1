# Paints Muah Muah Stellina v02's body texture: the three projected body regions (front, back and the sharper face
# square) on a copy of the atlas that paint_atlas.ps1 made from stellina_atlas_v02.json. Every other pixel stays the
# same, so the gold and the Diamond textures share one UV layout.
#   gold:    the card's warm gold ramp (orange at the feet, butter at the tips) with white star glints
#   diamond: the Diamond Stellina (Mythic): pale-blue to ice-white crystal ramp, soft facets, the same white glints
# Both paint her eyes under the heart shades: left eye open with lashes and a violet iris, right eye a closed wink arc.
# The regions are planar projections of the body's (x, z), the same maps lowpoly_stellina_v02.py writes as UVs, so
# everything here is placed in studs and lines up across the region seams.
# Windows PowerShell 5.1 + System.Drawing. Usage:
#   & .\paint_atlas.ps1 -Layout .\stellina_atlas_v02.json -Out <base.png>
#   & .\paint_stellina_body.ps1 -Base <base.png> -Style gold -Out <Stellina_Atlas_v02.png>
#   & .\paint_stellina_body.ps1 -Base <base.png> -Style diamond -Out <Stellina_Diamond_Atlas_v02.png>
param(
    [Parameter(Mandatory = $true)][string]$Base,
    [Parameter(Mandatory = $true)][ValidateSet("gold", "diamond")][string]$Style,
    [Parameter(Mandatory = $true)][string]$Out,
    [string]$Layout = (Join-Path $PSScriptRoot "stellina_atlas_v02.json"),
    [int]$Seed = 7
)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

$L = Get-Content -Raw -Encoding UTF8 $Layout | ConvertFrom-Json
$sty = $L.body_styles.$Style
$P = $L.body_proj; $F = $L.face_rect; $E = $L.eyes
$pad = [double]$L.body_pad

function Get-Col([string]$hex, [int]$alpha = 255) {
    $h = $hex.TrimStart('#')
    return [System.Drawing.Color]::FromArgb([math]::Max(0, [math]::Min(255, $alpha)), [Convert]::ToInt32($h.Substring(0, 2), 16),
        [Convert]::ToInt32($h.Substring(2, 2), 16), [Convert]::ToInt32($h.Substring(4, 2), 16))
}

$src = [System.Drawing.Image]::FromFile((Resolve-Path $Base).Path)
$bmp = New-Object System.Drawing.Bitmap($src.Width, $src.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.DrawImage($src, 0, 0, $src.Width, $src.Height)
$src.Dispose()
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality

# ---------------------------------------------------------------- regions: world (x, z) in studs -> atlas pixels
function New-Region($r, [double]$x0, [double]$x1, [double]$z0, [double]$z1, [bool]$mirror) {
    return @{ X = [double]$r.x; Y = [double]$r.y; W = [double]$r.w; H = [double]$r.h; X0 = $x0; X1 = $x1; Z0 = $z0; Z1 = $z1;
              M = $mirror; S = [double]$r.w / ($x1 - $x0) }
}
$front = New-Region $L.body_front ([double]$P.xmin) ([double]$P.xmax) ([double]$P.zmin) ([double]$P.zmax) $false
$back = New-Region $L.body_back ([double]$P.xmin) ([double]$P.xmax) ([double]$P.zmin) ([double]$P.zmax) $true
$face = New-Region $L.body_face ([double]$F.xmin) ([double]$F.xmax) ([double]$F.zmin) ([double]$F.zmax) $false

function Get-PX($Rg, [double]$x) { $u = ($x - $Rg.X0) / ($Rg.X1 - $Rg.X0); if ($Rg.M) { $u = 1.0 - $u }; return $Rg.X + $u * $Rg.W }
function Get-PY($Rg, [double]$z) { return $Rg.Y + (1.0 - ($z - $Rg.Z0) / ($Rg.Z1 - $Rg.Z0)) * $Rg.H }
function Get-Pt($Rg, [double]$x, [double]$z) { return New-Object System.Drawing.PointF([single](Get-PX $Rg $x), [single](Get-PY $Rg $z)) }
function Get-Padded($Rg) {
    return New-Object System.Drawing.RectangleF([single]($Rg.X - $pad), [single]($Rg.Y - $pad), [single]($Rg.W + 2 * $pad), [single]($Rg.H + 2 * $pad))
}
function Set-RegionClip($Rg) { $g.SetClip((Get-Padded $Rg)) }

# ---------------------------------------------------------------- 1) the colour ramp, by height
function Add-Ramp($Rg) {
    Set-RegionClip $Rg
    $p0 = Get-Pt $Rg 0.0 ([double]$P.zmin)
    $p1 = Get-Pt $Rg 0.0 ([double]$P.zmax)
    $br = New-Object System.Drawing.Drawing2D.LinearGradientBrush($p0, $p1, [System.Drawing.Color]::Black, [System.Drawing.Color]::White)
    $n = $sty.stops.Count
    $cb = New-Object System.Drawing.Drawing2D.ColorBlend($n)
    $cols = New-Object 'System.Drawing.Color[]' $n
    $pos = New-Object 'single[]' $n
    for ($k = 0; $k -lt $n; $k++) { $pos[$k] = [single]$sty.stops[$k][0]; $cols[$k] = Get-Col $sty.stops[$k][1] }
    $cb.Colors = $cols; $cb.Positions = $pos
    $br.InterpolationColors = $cb
    $br.WrapMode = [System.Drawing.Drawing2D.WrapMode]::TileFlipXY
    $g.FillRectangle($br, (Get-Padded $Rg))
    $br.Dispose()
}

# ---------------------------------------------------------------- 2) crystal facets (diamond): a jittered triangle net
$rnd = New-Object System.Random($Seed)
function New-Facets([double]$cell) {
    $nx = [int][math]::Ceiling(([double]$P.xmax - [double]$P.xmin) / $cell)
    $nz = [int][math]::Ceiling(([double]$P.zmax - [double]$P.zmin) / $cell)
    $grid = @{}
    for ($i = 0; $i -le $nx; $i++) {
        for ($j = 0; $j -le $nz; $j++) {
            $jx = $(if ($i -gt 0 -and $i -lt $nx) { ($rnd.NextDouble() - 0.5) * 0.7 * $cell } else { 0.0 })
            $jz = $(if ($j -gt 0 -and $j -lt $nz) { ($rnd.NextDouble() - 0.5) * 0.7 * $cell } else { 0.0 })
            $grid["$i,$j"] = @(([double]$P.xmin + $i * $cell + $jx), ([double]$P.zmin + $j * $cell + $jz))
        }
    }
    $tris = New-Object System.Collections.ArrayList
    for ($i = 0; $i -lt $nx; $i++) {
        for ($j = 0; $j -lt $nz; $j++) {
            $a = $grid["$i,$j"]; $b = $grid["$($i + 1),$j"]; $c = $grid["$($i + 1),$($j + 1)"]; $d = $grid["$i,$($j + 1)"]
            if ($rnd.NextDouble() -lt 0.5) { $t1 = @($a, $b, $c); $t2 = @($a, $c, $d) } else { $t1 = @($a, $b, $d); $t2 = @($b, $c, $d) }
            foreach ($t in @($t1, $t2)) {
                [void]$tris.Add(@{ P = $t; V = ($rnd.NextDouble() * 2.0 - 1.0); E = (0.3 + 0.7 * $rnd.NextDouble()) })
            }
        }
    }
    return $tris
}
function Add-Facets($Rg, $tris) {
    Set-RegionClip $Rg
    $lw = [single][math]::Max(1.0, 0.016 * $Rg.S)
    foreach ($t in $tris) {
        $pts = [System.Drawing.PointF[]]@((Get-Pt $Rg $t.P[0][0] $t.P[0][1]), (Get-Pt $Rg $t.P[1][0] $t.P[1][1]), (Get-Pt $Rg $t.P[2][0] $t.P[2][1]))
        $v = [double]$t.V
        if ($v -ge 0) { $col = Get-Col $sty.facet_light ([int]($v * [double]$sty.facet_light_alpha)) }
        else { $col = Get-Col $sty.facet_dark ([int](-$v * [double]$sty.facet_dark_alpha)) }
        $br = New-Object System.Drawing.SolidBrush $col
        $g.FillPolygon($br, $pts); $br.Dispose()
        $pen = New-Object System.Drawing.Pen((Get-Col $sty.facet_line ([int]([double]$t.E * [double]$sty.facet_line_alpha))), $lw)
        $g.DrawPolygon($pen, $pts); $pen.Dispose()
    }
}

# ---------------------------------------------------------------- 3) white four-point star glints with a soft glow
function Add-Glint($Rg, [double]$x, [double]$z, [double]$r) {
    Set-RegionClip $Rg
    $c = Get-Pt $Rg $x $z
    $rr = $r * $Rg.S
    $gp = New-Object System.Drawing.Drawing2D.GraphicsPath
    $gr = $rr * 1.1
    $gp.AddEllipse([single]($c.X - $gr), [single]($c.Y - $gr), [single](2 * $gr), [single](2 * $gr))
    $pb = New-Object System.Drawing.Drawing2D.PathGradientBrush($gp)
    $pb.CenterColor = Get-Col $sty.glow ([int]$sty.glow_alpha)
    $pb.SurroundColors = [System.Drawing.Color[]]@((Get-Col $sty.glow 0))
    $g.FillPath($pb, $gp); $pb.Dispose(); $gp.Dispose()
    $pts = New-Object 'System.Drawing.PointF[]' 8
    for ($i = 0; $i -lt 8; $i++) {
        $a = ($i * 45.0) * [math]::PI / 180.0
        $rad = $(if ($i % 2 -eq 0) { $rr } else { $rr * 0.27 })
        $pts[$i] = New-Object System.Drawing.PointF([single]($c.X + $rad * [math]::Cos($a)), [single]($c.Y - $rad * [math]::Sin($a)))
    }
    $pen = New-Object System.Drawing.Pen((Get-Col $sty.edge ([int]$sty.edge_alpha)), [single][math]::Max(1.2, 0.024 * $Rg.S))
    $pen.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
    $g.DrawPolygon($pen, $pts); $pen.Dispose()
    $br = New-Object System.Drawing.SolidBrush (Get-Col "#FFFFFF")
    $g.FillPolygon($br, $pts); $br.Dispose()
}

# ---------------------------------------------------------------- 4) eyes (under the shades; front and face square)
function Add-SoftOval($Rg, [double]$x, [double]$z, [double]$rx, [double]$rz, [string]$hex, [int]$alpha) {
    $cx = Get-PX $Rg $x; $cy = Get-PY $Rg $z; $ax = $rx * $Rg.S; $az = $rz * $Rg.S
    $gp = New-Object System.Drawing.Drawing2D.GraphicsPath
    $gp.AddEllipse([single]($cx - $ax), [single]($cy - $az), [single](2 * $ax), [single](2 * $az))
    $pb = New-Object System.Drawing.Drawing2D.PathGradientBrush($gp)
    $pb.CenterColor = Get-Col $hex $alpha
    $pb.SurroundColors = [System.Drawing.Color[]]@((Get-Col $hex 0))
    $g.FillPath($pb, $gp); $pb.Dispose(); $gp.Dispose()
}
function Add-Disc([double]$cx, [double]$cy, [double]$r, [string]$hex, [int]$alpha = 255) {
    $br = New-Object System.Drawing.SolidBrush (Get-Col $hex $alpha)
    $g.FillEllipse($br, [single]($cx - $r), [single]($cy - $r), [single](2 * $r), [single](2 * $r)); $br.Dispose()
}
function Add-Lash([double]$bx, [double]$by, [double]$angDeg, [double]$len, [double]$w) {
    # a tapered stroke from (bx, by) in screen direction angDeg (0 = right, 90 = down)
    $a = $angDeg * [math]::PI / 180.0
    $dx = [math]::Cos($a); $dy = [math]::Sin($a)
    $nx = -$dy; $ny = $dx
    $tipX = $bx + $dx * $len; $tipY = $by + $dy * $len
    $midX = $bx + $dx * $len * 0.55 + $nx * $len * 0.08; $midY = $by + $dy * $len * 0.55 + $ny * $len * 0.08
    $pts = [System.Drawing.PointF[]]@(
        (New-Object System.Drawing.PointF([single]($bx + $nx * $w / 2), [single]($by + $ny * $w / 2))),
        (New-Object System.Drawing.PointF([single]($midX + $nx * $w * 0.3), [single]($midY + $ny * $w * 0.3))),
        (New-Object System.Drawing.PointF([single]$tipX, [single]$tipY)),
        (New-Object System.Drawing.PointF([single]($midX - $nx * $w * 0.3), [single]($midY - $ny * $w * 0.3))),
        (New-Object System.Drawing.PointF([single]($bx - $nx * $w / 2), [single]($by - $ny * $w / 2))))
    $br = New-Object System.Drawing.SolidBrush (Get-Col $E.line)
    $g.FillPolygon($br, $pts); $br.Dispose()
}
function Add-Eyes($Rg) {
    Set-RegionClip $Rg
    $s = $Rg.S
    $rx = [double]$E.rx * $s; $ry = [double]$E.ry * $s
    # glam: a soft violet shadow over each eye (violet, never pink)
    Add-SoftOval $Rg ([double]$E.open[0]) ([double]$E.open[1] + 0.05) ([double]$E.rx * 1.45) ([double]$E.ry * 1.1) "#8A5CFF" 120
    Add-SoftOval $Rg ([double]$E.wink[0]) ([double]$E.wink[1] + 0.04) ([double]$E.rx * 1.45) ([double]$E.ry * 0.95) "#8A5CFF" 110
    # her left eye (+x, the viewer's right): open, violet iris, lashes flaring outward
    $cx = Get-PX $Rg ([double]$E.open[0]); $cy = Get-PY $Rg ([double]$E.open[1])
    $eye = New-Object System.Drawing.Drawing2D.GraphicsPath
    $eye.AddEllipse([single]($cx - $rx), [single]($cy - $ry), [single](2 * $rx), [single](2 * $ry))
    $br = New-Object System.Drawing.SolidBrush (Get-Col $E.white); $g.FillPath($br, $eye); $br.Dispose()
    $g.SetClip($eye, [System.Drawing.Drawing2D.CombineMode]::Intersect)
    $ix = $cx + [double]$E.look[0] * $s; $iy = $cy - [double]$E.look[1] * $s; $ir = [double]$E.iris_r * $s
    Add-Disc $ix $iy $ir $E.iris_rim
    Add-Disc $ix $iy ($ir * 0.84) $E.iris
    Add-Disc $ix ($iy + $ir * 0.38) ($ir * 0.5) $E.iris_light 170
    Add-Disc $ix $iy ([double]$E.pupil_r * $s) $E.pupil
    Add-Disc ($ix - 0.036 * $s) ($iy - 0.04 * $s) (0.034 * $s) "#FFFFFF"
    Add-Disc ($ix + 0.04 * $s) ($iy + 0.036 * $s) (0.016 * $s) "#FFFFFF"
    $br = New-Object System.Drawing.SolidBrush (Get-Col "#3A2A55" 60)     # a soft lid shadow at the top of the white
    $g.FillEllipse($br, [single]($cx - $rx * 1.2), [single]($cy - $ry * 1.55), [single](2.4 * $rx), [single](1.2 * $ry)); $br.Dispose()
    Set-RegionClip $Rg
    $pen = New-Object System.Drawing.Pen((Get-Col $E.line), [single]([double]$E.line_w * $s))
    $g.DrawPath($pen, $eye); $pen.Dispose()
    $pen = New-Object System.Drawing.Pen((Get-Col $E.line), [single]([double]$E.lid_w * $s))
    $pen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round; $pen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
    $g.DrawArc($pen, [single]($cx - $rx), [single]($cy - $ry), [single](2 * $rx), [single](2 * $ry), [single]188, [single]164)
    $pen.Dispose()
    $eye.Dispose()
    $ll = [double]$E.lash * $s; $lw = [double]$E.lash_w * $s
    foreach ($lash in @(@(292, 276, 0.75), @(318, 300, 0.95), @(342, 326, 1.1), @(358, 350, 0.8))) {
        $a = $lash[0] * [math]::PI / 180.0
        Add-Lash ($cx + $rx * [math]::Cos($a)) ($cy + $ry * [math]::Sin($a)) $lash[1] ($ll * $lash[2]) $lw
    }
    # her right eye (-x, the viewer's left): a closed wink arc, lashes at the outer end
    $cx = Get-PX $Rg ([double]$E.wink[0]); $cy = Get-PY $Rg ([double]$E.wink[1])
    $ah = $ry * 1.25
    $pen = New-Object System.Drawing.Pen((Get-Col $E.line), [single]([double]$E.lid_w * 1.15 * $s))
    $pen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round; $pen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
    $g.DrawArc($pen, [single]($cx - $rx), [single]($cy - $ah * 0.45), [single](2 * $rx), [single](2 * $ah), [single]198, [single]144)
    $pen.Dispose()
    $a = 198 * [math]::PI / 180.0
    $ex = $cx + $rx * [math]::Cos($a); $ey = $cy - $ah * 0.45 + $ah + $ah * [math]::Sin($a)
    Add-Lash $ex $ey 205 ($ll * 0.8) $lw
    Add-Lash ($ex + 0.03 * $s) ($ey - 0.035 * $s) 228 ($ll * 0.95) $lw
}

# ---------------------------------------------------------------- paint
foreach ($Rg in @($front, $back, $face)) { Add-Ramp $Rg }
if ([double]$sty.facets -gt 0) {
    $ft = New-Facets ([double]$sty.facets)
    $bt = New-Facets ([double]$sty.facets)
    Add-Facets $front $ft; Add-Facets $face $ft; Add-Facets $back $bt
}
foreach ($gl in $L.glints) {
    $x = [double]$gl[0]; $z = [double]$gl[1]; $r = [double]$gl[2]
    if ($gl[3] -eq "front") { Add-Glint $front $x $z $r; Add-Glint $face $x $z $r } else { Add-Glint $back $x $z $r }
}
Add-Eyes $front
Add-Eyes $face
$g.ResetClip()
$g.Dispose()
$dir = Split-Path -Parent $Out
if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Force $dir | Out-Null }
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
"painted $Style -> $Out"

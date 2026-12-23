# Preview sheet for a game-ready creature: concept card on the left, four views of the game model,
# a phone-size thumbnail and the budget line. Windows PowerShell 5.1 + System.Drawing.
#   & .\compose_gameready.ps1 -Dir ..\gameready\v01 -Version v01 -Concept ..\renders\p3\cards\CiakCiakPellicano_card_p3.jpg
# The defaults make the Pellicano sheet. Another creature passes its own file prefix and labels, e.g.
#   & .\compose_gameready.ps1 -Dir ..\gameready\stellina\v01 -Version v01 -Prefix Stellina -Bones 10 -ConceptTris 33488 `
#       -Concept ..\renders\p5\cards\MuahMuahStellina_card_p5.jpg -Title "Muah Muah Stellina - game-ready" `
#       -ConceptLabel "CONCEPT (funnier pass)" -PhoneText "still reads: heart shades, lips, boa"
param(
    [Parameter(Mandatory = $true)][string]$Dir,
    [Parameter(Mandatory = $true)][string]$Version,
    [Parameter(Mandatory = $true)][string]$Concept,
    [string]$Title = "Ciak Ciak Pellicano - game-ready",
    [string]$ConceptLabel = "CONCEPT (glow-up pass 3)",
    [string]$Prefix = "Pellicano",       # render files are <Prefix>_<Version>_<view>.png
    [int]$ConceptTris = 28840,
    [int]$Bones = 11,
    [string]$PhoneText = "still reads: beak, eyes, beret",
    [string]$Note = "Bone names and pivots from the Blender brief. FBX re-imported and checked. Not tested in Studio yet.",
    [string]$Out = ""                    # default: <Dir>\<Prefix>_<Version>_preview.jpg
)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

function Get-Col([string]$hex, [int]$alpha = 255) {
    $h = $hex.TrimStart('#')
    [System.Drawing.Color]::FromArgb($alpha, [Convert]::ToInt32($h.Substring(0, 2), 16), [Convert]::ToInt32($h.Substring(2, 2), 16), [Convert]::ToInt32($h.Substring(4, 2), 16))
}
function Get-AlphaBox($bmp) {
    # bounding box of the model (alpha > 200, so the soft floor shadow does not count), sampled every 4 px, padded
    $minX = $bmp.Width; $minY = $bmp.Height; $maxX = 0; $maxY = 0
    for ($y = 0; $y -lt $bmp.Height; $y += 4) {
        for ($x = 0; $x -lt $bmp.Width; $x += 4) {
            if ($bmp.GetPixel($x, $y).A -gt 200) {
                if ($x -lt $minX) { $minX = $x }; if ($x -gt $maxX) { $maxX = $x }
                if ($y -lt $minY) { $minY = $y }; if ($y -gt $maxY) { $maxY = $y }
            }
        }
    }
    $pad = 24
    $minX = [math]::Max(0, $minX - $pad); $minY = [math]::Max(0, $minY - $pad)
    $maxX = [math]::Min($bmp.Width - 1, $maxX + $pad); $maxY = [math]::Min($bmp.Height - 1, $maxY + $pad)
    New-Object System.Drawing.Rectangle($minX, $minY, ($maxX - $minX), ($maxY - $minY))
}
function Add-Panel($g, [int]$x, [int]$y, [int]$w, [int]$h) {
    $rect = New-Object System.Drawing.Rectangle($x, $y, $w, $h)
    $br = New-Object System.Drawing.Drawing2D.LinearGradientBrush($rect, (Get-Col "#EEF1F7"), (Get-Col "#C9D2E3"), [single]90)
    $g.FillRectangle($br, $rect); $br.Dispose()
}
function Add-Fit($g, $img, $src, [int]$x, [int]$y, [int]$w, [int]$h) {
    $s = [math]::Min($w / $src.Width, $h / $src.Height)
    $dw = [int]($src.Width * $s); $dh = [int]($src.Height * $s)
    $dx = $x + [int](($w - $dw) / 2); $dy = $y + [int](($h - $dh) / 2)
    $g.DrawImage($img, (New-Object System.Drawing.Rectangle($dx, $dy, $dw, $dh)), $src, [System.Drawing.GraphicsUnit]::Pixel)
}
function Add-FitWhole($g, $img, $box, [int]$x, [int]$y, [int]$w, [int]$h, $clip) {
    # scale so $box (the model) fits x,y,w,h, but draw the WHOLE image (soft shadows included), clipped to $clip
    $s = [math]::Min($w / $box.Width, $h / $box.Height)
    $dx = $x + ($w - $box.Width * $s) / 2 - $box.X * $s
    $dy = $y + ($h - $box.Height * $s) / 2 - $box.Y * $s
    $g.SetClip($clip)
    $g.DrawImage($img, (New-Object System.Drawing.RectangleF([single]$dx, [single]$dy, [single]($img.Width * $s), [single]($img.Height * $s))))
    $g.ResetClip()
}
function Add-Label($g, [string]$text, [int]$x, [int]$y, [int]$w, $font, [string]$hex) {
    $fmt = New-Object System.Drawing.StringFormat
    $fmt.Alignment = [System.Drawing.StringAlignment]::Center
    $br = New-Object System.Drawing.SolidBrush (Get-Col $hex)
    $g.DrawString($text, $font, $br, (New-Object System.Drawing.RectangleF([single]$x, [single]$y, [single]$w, [single]60)), $fmt)
    $br.Dispose()
}

$st = Get-Content -Raw (Join-Path $Dir "stats_$Version.json") | ConvertFrom-Json
$W = 2400; $H = 1400
$bmp = New-Object System.Drawing.Bitmap($W, $H)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
$g.Clear((Get-Col "#23202B"))

$fTitle = New-Object System.Drawing.Font("Arial Black", [single]40, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
$fLab = New-Object System.Drawing.Font("Segoe UI", [single]26, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
$fSmall = New-Object System.Drawing.Font("Segoe UI", [single]22, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
$fStat = New-Object System.Drawing.Font("Segoe UI", [single]27, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)

Add-Label $g ("{0} {1}" -f $Title, $Version) 0 22 $W $fTitle "#FFC93C"

# concept (left)
$con = [System.Drawing.Image]::FromFile($Concept)
Add-Fit $g $con (New-Object System.Drawing.Rectangle(0, 0, $con.Width, $con.Height)) 40 110 720 1080
Add-Label $g $ConceptLabel 40 1195 720 $fLab "#C9CEDC"
Add-Label $g ("{0:N0} triangles, many parts" -f $ConceptTris) 40 1235 720 $fSmall "#8E93A8"

# game model views
$views = @(
    @{ f = "34"; x = 800; y = 110; w = 800; h = 1080; lab = "3/4 FRONT" },
    @{ f = "front"; x = 1630; y = 110; w = 360; h = 530; lab = "FRONT" },
    @{ f = "side"; x = 2010; y = 110; w = 360; h = 530; lab = "SIDE" },
    @{ f = "back34"; x = 1630; y = 660; w = 360; h = 530; lab = "BACK" }
)
foreach ($v in $views) {
    Add-Panel $g $v.x $v.y $v.w $v.h
    $im = New-Object System.Drawing.Bitmap((Join-Path $Dir ("{0}_{1}_{2}.png" -f $Prefix, $Version, $v.f)))
    $box = Get-AlphaBox $im
    $clip = New-Object System.Drawing.Rectangle($v.x, $v.y, $v.w, ($v.h - 50))
    Add-FitWhole $g $im $box ($v.x + 20) ($v.y + 20) ($v.w - 40) ($v.h - 90) $clip
    Add-Label $g $v.lab $v.x ($v.y + $v.h - 44) $v.w $fSmall "#3A3F55"
    $im.Dispose()
}
# phone-size thumbnail: the 3/4 view at about the size a phone shows a guest from the lobby camera
$br = New-Object System.Drawing.SolidBrush (Get-Col "#3A3F55"); $g.FillRectangle($br, 2010, 660, 360, 530); $br.Dispose()
$br = New-Object System.Drawing.SolidBrush (Get-Col "#111118"); $g.FillRectangle($br, 2085, 690, 210, 360); $br.Dispose()
Add-Panel $g 2097 712 186 316
$im = New-Object System.Drawing.Bitmap((Join-Path $Dir ("{0}_{1}_34.png" -f $Prefix, $Version)))
$box = Get-AlphaBox $im
Add-FitWhole $g $im $box 2140 860 100 110 (New-Object System.Drawing.Rectangle(2097, 712, 186, 316))
$im.Dispose()
Add-Label $g "PHONE SIZE" 2010 1070 360 $fSmall "#FFFFFF"
Add-Label $g $PhoneText 2010 1110 360 $fSmall "#C9CEDC"

Add-Label $g ("GAME-READY {0}: {1:N0} triangles (budget 5,000) - 1 mesh - 1 material - 1024 texture - {3} bones - {2:N1} studs tall" -f $Version.ToUpper(), [int]$st.tris, [double]$st.height, $Bones) 800 1205 1570 $fStat "#FFFFFF"
Add-Label $g $Note 800 1255 1570 $fSmall "#C9CEDC"
Add-Label $g "Render preview in Blender; Roblox lighting will look a little flatter." 800 1295 1570 $fSmall "#8E93A8"

$con.Dispose()
$g.Dispose()
$outFile = if ($Out) { $Out } else { Join-Path $Dir ("{0}_{1}_preview.jpg" -f $Prefix, $Version) }
$enc = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq "image/jpeg" }
$ep = New-Object System.Drawing.Imaging.EncoderParameters(1)
$ep.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter([System.Drawing.Imaging.Encoder]::Quality, [long]90)
$bmp.Save($outFile, $enc, $ep)
$bmp.Dispose()
"preview written: $outFile"

# Full vs light game model, same camera and light: big crops side by side, then guest size on a phone (96, 64 and 36 px
# tall) on the carpet and on a seat, with how different the two are at each size (mean colour difference over the
# creature's pixels, 0 = identical, 255 = black against white).
#   .\compare_lod.ps1 -Rows @(@{name="..."; guest1=<full guest png>; guest2=<light guest png>; card1=<full card png>; card2=<light card png>; label1="v01: 2,803"; label2="v02: 1,952"}) -Out sheet.jpg
param([object[]]$Rows, [string]$Out, [string]$Title = "")
Add-Type -AssemblyName System.Drawing
$code = @"
using System; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;
public static class Lod {
  static byte[] Bytes(Bitmap b, out int stride) {
    BitmapData d = b.LockBits(new Rectangle(0,0,b.Width,b.Height), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
    stride = d.Stride; byte[] p = new byte[stride*b.Height]; Marshal.Copy(d.Scan0,p,0,p.Length); b.UnlockBits(d); return p; }
  // the creature's box: solid pixels only, so its see-through shadow is left out
  public static Rectangle Box(Bitmap b) {
    int s; byte[] p = Bytes(b, out s); int x0=b.Width,y0=b.Height,x1=0,y1=0;
    for (int y=0;y<b.Height;y++) for (int x=0;x<b.Width;x++) { int i=y*s+x*4;
      if (p[i+3]>120 && p[i]+p[i+1]+p[i+2]>40) { if(x<x0)x0=x; if(x>x1)x1=x; if(y<y0)y0=y; if(y>y1)y1=y; } }
    return new Rectangle(x0,y0,x1-x0+1,y1-y0+1); }
  // mean colour difference between two cells over pixels where either one shows the creature (differs from the ground)
  public static double Diff(Bitmap a, Bitmap b, Color g) {
    int sa,sb; byte[] p=Bytes(a,out sa), q=Bytes(b,out sb); double sum=0; int n=0;
    for (int y=0;y<a.Height;y++) for (int x=0;x<a.Width;x++) { int i=y*sa+x*4, j=y*sb+x*4;
      int da=Math.Abs(p[i]-g.B)+Math.Abs(p[i+1]-g.G)+Math.Abs(p[i+2]-g.R), db=Math.Abs(q[j]-g.B)+Math.Abs(q[j+1]-g.G)+Math.Abs(q[j+2]-g.R);
      if (da>24||db>24) { sum+=(Math.Abs(p[i]-q[j])+Math.Abs(p[i+1]-q[j+1])+Math.Abs(p[i+2]-q[j+2]))/3.0; n++; } }
    return n==0?0:sum/n; }
}
"@
Add-Type -TypeDefinition $code -ReferencedAssemblies System.Drawing
function New-Canvas([int]$w, [int]$h, $c) {
    $b = New-Object System.Drawing.Bitmap($w, $h, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($b)
    $g.InterpolationMode = 'HighQualityBicubic'; $g.PixelOffsetMode = 'HighQuality'; $g.TextRenderingHint = 'AntiAliasGridFit'
    if ($null -ne $c) { $g.Clear($c) }
    return @($b, $g)
}
$bg = [System.Drawing.ColorTranslator]::FromHtml("#1E2430"); $blue = [System.Drawing.ColorTranslator]::FromHtml("#5A7FB0")
$carpet = [System.Drawing.ColorTranslator]::FromHtml("#241820"); $seat = [System.Drawing.ColorTranslator]::FromHtml("#8E1F2F")
$white = [System.Drawing.Brushes]::White
$fT = New-Object System.Drawing.Font("Segoe UI Semibold", 15); $f = New-Object System.Drawing.Font("Segoe UI", 11)
$big = 330; $W = 2 * $big + 560; $rowH = $big + 34; $H = 44 + $Rows.Count * $rowH + 8
$cv = New-Canvas $W $H $bg; $sheet = $cv[0]; $gs = $cv[1]
$gs.DrawString($Title, $fT, $white, 12, 8)
$y = 44; $report = @()
foreach ($r in $Rows) {
    $k = 0
    foreach ($side in @(@($r.card1, $r.label1), @($r.card2, $r.label2))) {
        $im = [System.Drawing.Bitmap]::FromFile($side[0]); $bx = [Lod]::Box($im)
        $m = [int]([Math]::Max($bx.Width, $bx.Height) * 1.08)
        $src = New-Object System.Drawing.Rectangle([int]($bx.X + $bx.Width / 2 - $m / 2), [int]($bx.Y + $bx.Height / 2 - $m / 2), $m, $m)
        $dst = New-Object System.Drawing.Rectangle(($k * $big), $y, ($big - 4), ($big - 4))
        $gs.FillRectangle((New-Object System.Drawing.SolidBrush($blue)), $dst)
        $gs.DrawImage($im, $dst, $src, [System.Drawing.GraphicsUnit]::Pixel)
        $gs.DrawString("$($r.name) $($side[1])", $f, $white, ($k * $big + 6), ($y + $big - 1)); $im.Dispose(); $k++
    }
    $ia = [System.Drawing.Bitmap]::FromFile($r.guest1); $ib = [System.Drawing.Bitmap]::FromFile($r.guest2)
    # one crop for both, so any difference is the model's and not the framing's
    $bx = [System.Drawing.Rectangle]::Union([Lod]::Box($ia), [Lod]::Box($ib))
    $x = 2 * $big + 14
    foreach ($px in 96, 64, 36) {
        $sc = $px / [double]$bx.Height; $cw = [int][Math]::Ceiling($bx.Width * $sc) + 12; $ch = $px + 12
        $yy = $y + 24; $line = "$px px: "
        foreach ($ground in @(@($carpet, "carpet"), @($seat, "seat"))) {
            $cells = @()
            foreach ($im in $ia, $ib) {
                $c = New-Canvas $cw $ch $ground[0]
                $c[1].DrawImage($im, (New-Object System.Drawing.Rectangle(6, 6, ($cw - 12), $px)), $bx, [System.Drawing.GraphicsUnit]::Pixel)
                $c[1].Dispose(); $cells += $c[0]
            }
            $d = [Lod]::Diff($cells[0], $cells[1], $ground[0]); $line += "{0} {1:0.0}  " -f $ground[1], $d
            $gs.DrawImageUnscaled($cells[0], [int]$x, [int]$yy); $gs.DrawImageUnscaled($cells[1], [int]($x + $cw + 6), [int]$yy)
            if ($ground[1] -eq "carpet") { $gs.DrawString("$px px: v01, v02", $f, $white, $x, $y) }
            $yy += $ch + 8; $cells | ForEach-Object { $_.Dispose() }
        }
        $gs.DrawString(($line -replace '^\d+ px: ', 'diff: '), (New-Object System.Drawing.Font("Segoe UI", 9)), $white, $x, $yy)
        $report += "$($r.name) $line"; $x += 2 * $cw + 30
    }
    $ia.Dispose(); $ib.Dispose(); $y += $rowH
}
$enc = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
$ep = New-Object System.Drawing.Imaging.EncoderParameters(1)
$ep.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter([System.Drawing.Imaging.Encoder]::Quality, [long]93)
$sheet.Save($Out, $enc, $ep); $gs.Dispose(); $sheet.Dispose()
"sheet $Out ($W x $H)"; $report

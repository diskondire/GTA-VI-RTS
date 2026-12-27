# Build the optional tactical survey layer. Pass the public RydeME R1
# locations/index.luau. The game uses the resulting PNG only.
# Ober Driver's drop point list, (c) 2026 armaku. Licence: CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/), not MIT
# like the code. Use it, changed or not, but credit "Ober Driver by armaku" with a link to
# https://github.com/armaku-mods/OberDriver on your mod page or in your README, and keep these lines.
# Some positions: gtadb.org and all contributors, CC BY 4.0.
# RydeME R1 semantic annotations and source offsets. CC BY 4.0.
# Changes: extracted XYZ, aggregated 40 m cells, colored by elevation and
# plotted a north-up location density layer. It does not assert land cover.
param([Parameter(Mandatory)][string]$SurveyPath)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$cells=[ordered]@{}
$count=0
foreach ($line in Get-Content -LiteralPath $SurveyPath) {
    if ($line -notmatch '^\s*-?\d+,-?\d+,-?\d+,-?\d+,(-?\d+),(-?\d+),(-?\d+),-?\d+,?\s*$') {continue}
    $x=[math]::Round([int]$Matches[1]/400)*40
    $y=[math]::Round([int]$Matches[2]/400)*40
    $z=[int]$Matches[3]/10
    $cells["$x,$y"]=@((($x+10156)/14868*1024),((10742-$y)/19316*1332),$z)
    $count++
}
if ($count -ne 1372) {throw "Expected 1372 survey records, found $count"}
# Smooth the public samples into isolines. Values outside coverage are
# intentionally blank. No coastlines, roads or navigability are inferred.
if (-not ('RtsSurvey' -as [type])) {
Add-Type -TypeDefinition @'
using System;
public static class RtsSurvey {
    static byte Channel(double v) { return (byte)Math.Min(255, Math.Max(0, v)); }
    public static byte[] Plot(double[] xyz, int w, int h) {
        double[] d=new double[w*h], height=new double[w*h];
        byte[] rgb=new byte[w*h*4];
        for (int p=0; p<xyz.Length; p+=3) {
            double cx=xyz[p],cy=xyz[p+1];
            for (int y=Math.Max(0,(int)cy-51); y<=Math.Min(h-1,(int)cy+51); y++) {
                for (int x=Math.Max(0,(int)cx-51); x<=Math.Min(w-1,(int)cx+51); x++) {
                    double dx=cx-x,dy=cy-y,r2=dx*dx+dy*dy;
                    if (r2>2500) continue;
                    double t=1-r2/2500;
                    double k=t*t*t*t/(1+r2/350);
                    d[y*w+x]+=k;
                    height[y*w+x]+=k*xyz[p+2];
                }
            }
        }
        int[] bands=new int[w*h];
        for (int i=0; i<w*h; i++) {
            if (d[i]<=0.015) continue;
            height[i]/=d[i];
            bands[i]=1+(int)(Math.Log(1+d[i]*12)*1.45);
        }
        for (int y=0; y<h; y++) for (int x=0; x<w; x++) {
            int i=y*w+x, k=i*4, layer=bands[i];
            double r=14, g=31, b=40;
            if (layer>0) {
                int west=(x>0 ? i-1 : i), north=(y>0 ? i-w : i);
                double high=Math.Min(1,Math.Sqrt(Math.Max(0,height[i])/125));
                double relief=Math.Max(-16,Math.Min(16,(height[west]+height[north]-2*height[i])*2));
                double density=Math.Min(1,Math.Log(1+d[i]*5)/5);
                r=39+60*high+72*density+relief;
                g=72+35*high+63*density+relief;
                b=75-19*high+45*density+relief;
                bool major=bands[north]==0 || bands[west]==0;
                if (major) { r=123; g=158; b=143; }
                else if (bands[north]!=layer || bands[west]!=layer) { r+=25; g+=23; b+=16; }
                if (height[i]>18 && ((int)(height[west]/25)!=(int)(height[i]/25)
                    || (int)(height[north]/25)!=(int)(height[i]/25))) { r+=27; g+=18; b+=4; }
            }
            rgb[k]=Channel(b); rgb[k+1]=Channel(g); rgb[k+2]=Channel(r); rgb[k+3]=255;
        }
        return rgb;
    }
}
'@
}
$bmp=[System.Drawing.Bitmap]::new(1024,1332)
try {
    $points=[System.Collections.Generic.List[double]]::new()
    foreach ($pt in $cells.Values) { $points.AddRange([double[]]$pt) }
    $bytes=[RtsSurvey]::Plot($points.ToArray(),$bmp.Width,$bmp.Height)
    $area=[System.Drawing.Rectangle]::new(0,0,$bmp.Width,$bmp.Height)
    $data=$bmp.LockBits($area,'WriteOnly','Format32bppArgb')
    try {
        [System.Runtime.InteropServices.Marshal]::Copy($bytes,0,$data.Scan0,$bytes.Length)
    } finally { $bmp.UnlockBits($data) }
    $g=[System.Drawing.Graphics]::FromImage($bmp)
    $brush=[System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(177,235,222,164))
    try {
        foreach ($pt in $cells.Values) {
            $g.FillRectangle($brush,[single]($pt[0]-1),[single]($pt[1]-1),2,2)
        }
    } finally { $brush.Dispose(); $g.Dispose() }
    $bmp.Save((Join-Path $PSScriptRoot '..\scripts\lib\rts_chart.png'),[System.Drawing.Imaging.ImageFormat]::Png)
} finally { $bmp.Dispose() }
"Plotted $count samples in $($cells.Count) cells"

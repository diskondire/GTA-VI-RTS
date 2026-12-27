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
$bmp=[System.Drawing.Bitmap]::new(1024,1332)
$g=[System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(18,29,32))
$g.SmoothingMode='AntiAlias'
foreach ($radius in 46,26,13,6,2) {
    $alpha=if ($radius -gt 20){14}elseif ($radius -gt 6){20}elseif ($radius -gt 3){38}else{165}
    $brushes=foreach ($rgb in @(@(100,162,147),@(164,178,126),@(226,189,110))) {
        [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb($alpha,$rgb[0],$rgb[1],$rgb[2]))
    }
    foreach ($pt in $cells.Values) {
        $idx=if ($pt[2] -ge 90) {2} elseif ($pt[2] -ge 20) {1} else {0}
        $g.FillEllipse($brushes[$idx],[single]($pt[0]-$radius),[single]($pt[1]-$radius),$radius*2,$radius*2)
    }
    foreach ($brush in $brushes) {$brush.Dispose()}
}
$g.Dispose()
$bmp.Save((Join-Path $PSScriptRoot '..\scripts\lib\rts_chart.png'),[System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
"Plotted $count samples in $($cells.Count) cells"

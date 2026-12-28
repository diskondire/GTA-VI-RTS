# The commands use the unmodified pack silhouettes. Drawing a whole button
# as a cell keeps all twelve orders visible even in the busiest field.
function Get-CarbonColor($hex) { [Drawing.ColorTranslator]::FromHtml('#'+$hex) }
function Mix-CarbonColor($base,$tint,$amount) {
    [Drawing.Color]::FromArgb([int]($base.R+($tint.R-$base.R)*$amount),
        [int]($base.G+($tint.G-$base.G)*$amount),[int]($base.B+($tint.B-$base.B)*$amount))
}
function Write-CarbonIcon($name,$x,$y,$size,$paint) {
    $image=$art[$name]
    if (-not $image) {throw "Missing original icon $name"}
    $matrix=[Drawing.Imaging.ColorMatrix]::new()
    $matrix.Matrix00=0; $matrix.Matrix11=0; $matrix.Matrix22=0
    $matrix.Matrix40=$paint.R/255; $matrix.Matrix41=$paint.G/255; $matrix.Matrix42=$paint.B/255
    $attributes=[Drawing.Imaging.ImageAttributes]::new()
    $attributes.SetColorMatrix($matrix)
    $g.DrawImage($image,[Drawing.Rectangle]::new($x,$y,$size,$size),0,0,60,60,[Drawing.GraphicsUnit]::Pixel,$attributes)
    $attributes.Dispose()
}
function Write-CarbonCommands([bool]$additional=$false) {
    $control=Get-CarbonColor '141619'
    $border=Get-CarbonColor '4e5359'
    $label=Get-CarbonColor 'f0f1f2'
    $muted=Get-CarbonColor '85898d'
    $paint=[Drawing.SolidBrush]::new($border)
    $font=[Drawing.Font]::new($family,16,'Bold','Pixel')
    $commands=@(
        'advance|ATK MOVE|battle|ff8582','stop|STOP|cmd_stop|edc27c','hold|HOLD|cmd_hold|8dd59c','patrol|PATROL|cmd_patrol|79bfff',
        'garrison|GARRISON|building|8dd59c','seek|SEEK|lens|ff8582','follow|FOLLOW|eye|7cd6d2','formation|FORM|cmd_form|bfa7f0',
        'cars|VEHICLE|transport|7cd6d2','fire|FIRE|cmd_fire|ff8582','group|GROUP|group|bfa7f0','split|SPLIT|squad|bfa7f0',
        'exit|EXIT|leave|8dd59c','release|RELEASE|eye|7cd6d2','cancel|CANCEL|building|8dd59c',
        'holdfire|HOLD FIRE|cmd_fire|8dd59c','returnfire|RETURN FIRE|cmd_fire|edc27c','mixedfire|MIXED|cmd_fire|edc27c'
    )
    foreach ($cmd in $commands) {
        $id,$title,$icon,$hex=$cmd.Split('|')
        $accent=Get-CarbonColor $hex
        $wrap=$id -eq 'returnfire'
        $lines=if ($wrap) {$title.Split(' ')} else {$title}
        foreach ($state in 'off','idle','hot','lit') {
            $newState=($id -eq 'seek' -or $icon -eq 'cmd_fire') -and $state -ne 'off'
            if ($additional -ne $newState) {continue}
            if ($icon -eq 'cmd_fire' -and ($state -eq 'lit' -or ($state -eq 'off' -and $id -ne 'fire'))) {continue}
            Add-HudCell ('cmd_'+$id+'_'+$state) 106 72 $true
            $off=$state -eq 'off'
            $paint.Color=if ($state -in 'hot','lit') {$accent} else {$border}
            $g.FillRectangle($paint,0,0,106,72)
            $tint=if ($state -eq 'lit') {0.24} elseif ($state -eq 'hot') {0.12} else {0}
            $paint.Color=Mix-CarbonColor $control $accent $tint
            $g.FillRectangle($paint,2,2,102,68)
            if (-not $off) {
                $paint.Color=$accent
                $g.FillRectangle($paint,2,66,102,4)
            }
            $tint=if ($off) {$muted} else {$accent}
            if ($wrap) {Write-CarbonIcon $icon 40 3 26 $tint} else {Write-CarbonIcon $icon 37 9 32 $tint}
            $paint.Color=if ($off) {$muted} else {$label}
            $y=if ($wrap) {29.0} else {44.0}
            foreach ($line in $lines) {
                $width=$g.MeasureString($line,$font,160,$fmt).Width
                if ($width -gt 102) {throw "Order text too wide: $title"}
                $g.DrawString($line,$font,$paint,[single](53-$width/2),[single]$y,$fmt)
                $y+=17
            }
        }
    }
    $font.Dispose()
    $paint.Dispose()
}

function Write-CarbonShields($team,$side) {
    $paint=[Drawing.SolidBrush]::new($team)
    $path=[Drawing.Point[]]@([Drawing.Point]::new(1,1),[Drawing.Point]::new(70,1),[Drawing.Point]::new(70,73),
        [Drawing.Point]::new(36,88),[Drawing.Point]::new(1,73))
    foreach ($state in 'idle','hot','lit') {
        Add-HudCell "shield$($side)_$state" 72 90 $true
        $base=if ($state -eq 'idle') {Get-CarbonColor '323232'} else {Get-CarbonColor '434343'}
        $edge=if ($state -eq 'idle') {Get-CarbonColor '646464'} else {$team}
        $paint.Color=$base
        $g.FillPolygon($paint,$path)
        $paint.Color=if ($state -eq 'lit') {$team} else {Mix-CarbonColor (Get-CarbonColor '171717') $team 0.37}
        $g.FillRectangle($paint,2,2,68,26)
        $edgePen=[Drawing.Pen]::new($edge,2)
        $g.DrawPolygon($edgePen,$path)
        $edgePen.Dispose()
        $paint.Color=Get-CarbonColor '555555'
        $g.FillRectangle($paint,13,70,46,4)
    }
    $paint.Dispose()
}

# One sprite per individual, including brackets and the small health strip.
# Squads use one additional numeric cell. Vehicle counts remain independent.
function Write-CarbonMarkers($team,$side) {
    $panel=Get-CarbonColor '15191d'
    $paint=[Drawing.SolidBrush]::new($team)
    $digit=[Drawing.Font]::new($family,20,'Bold','Pixel')
    $digitWidth=$g.MeasureString('1',$digit,60,$fmt).Width
    $brackets=[Drawing.Pen]::new((Get-CarbonColor 'e8e4d7'),1.5)
    foreach ($selected in 0,1) {
        $edge=if ($selected) {$team} else {Get-CarbonColor '454c52'}
        $rim=[Drawing.Pen]::new($edge,1.5)
        foreach ($variant in @('car','team')+(0..10)) {
            $car=$variant -eq 'car'
            $width=if ($car) {80} else {66}
            Add-HudCell "mark$($side)_$($selected)_$variant" $width 70 $true
            $paint.Color=$panel
            $g.FillRectangle($paint,6,6,($width-12),53)
            $g.DrawRectangle($rim,6,6,($width-12),53)
            if ($car) {Write-CarbonIcon 'transport' 13 20 25 $team}
            else {
                $paint.Color=$team
                $g.FillEllipse($paint,15,27,11,11)
            }
            if ($selected) {
                foreach ($x in 1,($width-1)) {
                    $dx=if ($x -eq 1) {10} else {-10}
                    foreach ($y in 1,64) {
                        $dy=if ($y -eq 1) {10} else {-10}
                        $g.DrawLine($brackets,$x,$y,($x+$dx),$y)
                        $g.DrawLine($brackets,$x,$y,$x,($y+$dy))
                    }
                }
            }
            if ($variant -is [int]) {
                $g.DrawString('1',$digit,$paper,[single](41-$digitWidth/2),20.0,$fmt)
                if ($selected -or $variant -lt 10) {
                    $paint.Color=Get-CarbonColor '41474c'
                    $g.FillRectangle($paint,7,65,52,3)
                    $paint.Color=Get-CarbonColor '72c98d'
                    $g.FillRectangle($paint,7,65,([math]::Max(2,[int](5.2*$variant))),3)
                }
            }
        }
        $rim.Dispose()
    }
    $paint.Dispose()
    $brackets.Dispose()
    $digit.Dispose()
}

function Write-CarbonArt {
    $side=0
    foreach ($hex in '36b8ee','f06b6c','72c98d','b39aee') {
        $side++
        Write-CarbonShields (Get-CarbonColor $hex) $side
    }
    Write-CarbonCommands
    $side=0
    foreach ($hex in '36b8ee','f06b6c','72c98d','b39aee') {
        $side++
        Write-CarbonMarkers (Get-CarbonColor $hex) $side
    }
    # Preserve every existing command and marker at its original raster origin.
    Write-CarbonCommands $true
}

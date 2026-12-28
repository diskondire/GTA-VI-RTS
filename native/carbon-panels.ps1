# Fixed geometry for the Carbon HUD. The game bridge spends one piece per
# rectangle, icon or caption. Collapse each static layer to one UV, leaving
# the live text, counts, health strips and hit tests in Luau. The overlay
# paints those same layers directly, without loading this second texture.
function Add-Panel([string]$name,[int]$w,[int]$h) {
    Add-HudCell ('p_'+$name) ($w*2) ($h*2) $false
}
function Write-PanelRect($x,$y,$w,$h,$tone) {
    $brush.Color=$tone
    $g.FillRectangle($brush,[single]($x*2),[single]($y*2),[single]($w*2),[single]($h*2))
}
function Write-PanelBox($x,$y,$w,$h,$tone,$edge=$line) {
    Write-PanelRect $x $y $w $h $edge
    Write-PanelRect ($x+1) ($y+1) ($w-2) ($h-2) $tone
}
function Write-PanelText($label,$x,$y,$size,$tone,[bool]$center=$false,[bool]$light=$false) {
    $style=if ($light) {'Regular'} else {'Bold'}
    $k="$style$size"
    if (-not $fonts.ContainsKey($k)) {$fonts[$k]=[Drawing.Font]::new($family,($size*2),$style,'Pixel')}
    $font=$fonts[$k]
    $brush.Color=$tone
    $left=$x*2
    if ($center) {$left-=$g.MeasureString($label,$font,540,$fmt).Width/2}
    $g.DrawString($label,$font,$brush,[single]$left,[single]($y*2),$fmt)
}
function Write-PanelTeam($side,$x,$y,$state) {
    $tint=$teams[$side-1]
    $edge=if ($state -eq 'idle') {Mix-CarbonColor $surface $tint 0.60} else {$tint}
    $mix=if ($state -eq 'hot') {0.24} elseif ($state -eq 'lit') {0.16} else {0.10}
    Write-PanelBox $x $y 104 24 (Mix-CarbonColor $surface $tint $mix) $edge
    Write-CarbonIcon 'person' (2*$x+11) (2*$y+11) 26 $tint
    Write-PanelText $names[$side-1] ($x+23) ($y+6) 10 $white
}
function Write-PanelCommand {
    foreach ($sides in 2,3,4) {
        $h=if ($sides -eq 2) {103} else {130}
        Add-Panel "teams$sides" 228 $h
        Write-PanelBox 0 0 228 $h $panel
        Write-PanelText 'COMMAND TEAMS' 8 9 11 $white
        Write-PanelBox 174 8 46 16 $surface
        Write-PanelText "$sides SIDES" 197 10 9 $dim $true $true
        for ($side=1;$side -le $sides;$side++) {
            Write-PanelTeam $side (8+(($side-1)%2)*108) (27+[math]::Floor(($side-1)/2)*27) 'idle'
        }
        Write-PanelText 'SWITCH TEAMS' 61 ($h-48) 9 $dim $false $true
        foreach ($i in 0,1) {
            $x=134+$i*18
            Write-PanelBox $x ($h-49) 15 13 $raised
            Write-PanelText @(',','.')[$i] ($x+7.5) ($h-51) 11 $white $true
            Write-PanelBox (8+$i*108) ($h-31) 104 23 $control
            Write-PanelText @('RECENTER','WAYPOINT')[$i] (60+$i*108) ($h-25.5) 10 $white $true
        }
    }
}
function Write-PanelBadges {
    foreach ($side in 1..4) {
        $tint=$teams[$side-1]
        foreach ($lit in 0,1) {
            $state=if ($lit) {'lit'} else {'idle'}
            $tone=if ($lit) {Get-CarbonColor '0c0d0e'} else {$white}
            $rect=$icons["shield$($side)_$state"]
            foreach ($n in 1..9) {
                foreach ($icon in 'person','group','transport') {
                    Add-Panel "badge$($side)_$($n)_$($icon)_$state" 36 45
                    $g.DrawImage($bmp,[Drawing.Rectangle]::new(0,0,72,90),$rect,[Drawing.GraphicsUnit]::Pixel)
                    Write-PanelText "$n" 18 1 10 $tone $true
                    Write-CarbonIcon $icon 7 34 30 $white
                }
            }
        }
    }
}
function Write-PanelControls {
    foreach ($i in 0..3) {
        $label=@('MENU','UNITS','MAP','TEAMS')[$i]
        $icon=@('nav_menu','nav_units','nav_map','nav_teams')[$i]
        $width=@(91,91,81,98)[$i]
        foreach ($state in 'idle','lit','hot') {
            Add-Panel "nav$($i+1)_$state" $width 36
            $tone=if ($state -eq 'lit') {$active} elseif ($state -eq 'hot') {$hover} else {$panel}
            $edge=if ($state -eq 'idle') {$line} else {$accent}
            Write-PanelBox 0 0 $width 36 $tone $edge
            if ($state -eq 'lit') {Write-PanelRect 1 33 ($width-2) 2 $accent}
            Write-CarbonIcon $icon 25 19 34 $white
            Write-PanelText $label 38 10 12 $white
        }
    }
    foreach ($side in 1..4) {
        foreach ($state in 'lit','hot') {
            Add-Panel "side$($side)_$state" 104 24
            Write-PanelTeam $side 0 0 $state
        }
    }
    foreach ($text in 'UNITS','GROUPS','MODULES','PERSONNEL','VEHICLES','PRESETS','SAVED','BUILD') {
        $main=$text -in 'UNITS','GROUPS','MODULES'
        $width=if ($text -in 'PERSONNEL','VEHICLES') {148} else {97}
        $high=if ($main) {25} else {23}
        foreach ($lit in 0,1) {
            Add-Panel "tab$($text)_$lit" $width $high
            if ($lit) {
                Write-PanelBox 0 0 $width $high $active $accent
                Write-PanelRect 1 ($high-3) ($width-2) 2 $accent
            } else {Write-PanelBox 0 0 $width $high $control}
            Write-PanelText $text ($width*0.5) (($high-12.2)*0.5) 10 $white $true
        }
    }
}

function Write-CarbonPlates {
    $cursor=@{x=3;y=3;row=0}
    $texture=[Drawing.Bitmap]::new(2048,2048)
    $g=[Drawing.Graphics]::FromImage($texture)
    $g.TextRenderingHint='AntiAlias'
    $brush=[Drawing.SolidBrush]::new([Drawing.Color]::White)
    $fonts=@{}
    $white=Get-CarbonColor 'f0f1f2'
    $dim=Get-CarbonColor 'b7bcc2'
    $surface=Get-CarbonColor '15191d'
    $panel=Get-CarbonColor '1b1d20'
    $raised=Get-CarbonColor '26292c'
    $hover=Get-CarbonColor '34383c'
    $line=Get-CarbonColor '4e5359'
    $accent=Get-CarbonColor 'd2d8de'
    $control=Get-CarbonColor '141619'
    $active=Get-CarbonColor '373d43'
    $teams=@('36b8ee','f06b6c','72c98d','b39aee') | ForEach-Object {Get-CarbonColor $_}
    $names='BLUE','RED','GREEN','VIOLET'
    try {
        Add-Panel 'factions' 71 198
        $row=0
        foreach ($name in 'All factions','Police','Mafia','Security','Cartel','Dealer','Rangers','Kingfishers') {
            Write-PanelBox 0 $row 71 23 $control
            Write-PanelText $name 5 ($row+5) 10 $white $false $true
            $row+=25
        }
        Write-PanelCommand
        foreach ($i in 1..5) {
            Add-Panel "member$i" 24 48
            Write-CarbonIcon 'person' 2 6 44 $white
            Write-PanelRect 0 29 24 3 $line
            Write-PanelText "$i" 12 35 9 $dim $true $true
        }
        foreach ($icon in 'group','squad','person','transport') {
            foreach ($state in 'idle','lit') {
                $high=if ($icon -in 'group','squad') {76} else {66}
                Add-Panel "card$($icon)_$state" 107 $high
                if ($state -eq 'lit') {Write-PanelBox 0 0 107 $high $active $accent}
                else {Write-PanelBox 0 0 107 $high $raised}
                Write-CarbonIcon $icon 12 10 36 $white
            }
        }
        Write-PanelBadges
        Write-PanelControls
        $texture.Save((Join-Path $target 'rts_panels.png'),[Drawing.Imaging.ImageFormat]::Png)
        "Packed Carbon panels, $($cursor.y+$cursor.row) of 2048 rows"
    } finally {
        $g.Dispose()
        $texture.Dispose()
        $brush.Dispose()
        foreach ($font in $fonts.Values) {$font.Dispose()}
    }
}

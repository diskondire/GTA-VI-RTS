# One game sprite per label or badge. The overlay uses individual icons
# extracted from the same cells. Run locally with PowerShell on Windows.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression.FileSystem
$target = Join-Path $PSScriptRoot '..\scripts\lib'
$pack = Join-Path $PSScriptRoot '..\docs\ui-preview\compact-catalogue\GTA_RTS_GTA_Theme_Pack.zip'

function Read-HudManifest($archive, $name) {
    $reader=[IO.StreamReader]::new($archive.GetEntry($name).Open())
    try { $reader.ReadToEnd() | ConvertFrom-Json } finally { $reader.Dispose() }
}

function Read-HudBitmap($archive, $name) {
    $stream=$archive.GetEntry($name).Open()
    try {
        $png=[Drawing.Bitmap]::new($stream)
        try {
            # Detach the pixels before closing the ZIP stream.
            $png.Clone([Drawing.Rectangle]::new(0,0,$png.Width,$png.Height),[Drawing.Imaging.PixelFormat]::Format32bppArgb)
        } finally { $png.Dispose() }
    } finally { $stream.Dispose() }
}

# Blue/Red markers in legacy/ already contain the team ring and selection
# indicator. Additional actions use the pack's padded, neutral UV metadata.
# The raised hand is a selected-unit order. The pause icon is for battles.
$aliases=@{
    group='team'; lens='search'; pin='locations'; battle='battles'; move='move'
    target='attack'; leave='unload'; placecursor='target-marker'; collapse='collapse'; right='expand'
    squad='squad'; hold='stop'; follow='follow'; board='board'; drive='drive'
}
$art=@{}
$archive=[IO.Compression.ZipFile]::OpenRead($pack)
try {
    $legacy=Read-HudManifest $archive 'legacy-mapping.json'
    foreach ($entry in $legacy.replacements) {
        $art[$entry.legacyKey]=Read-HudBitmap $archive $entry.png
    }
    $atlas=Read-HudManifest $archive 'atlas/street-symbols.json'
    $neutral=Read-HudBitmap $archive ('atlas/'+$atlas.texture)
    try {
        foreach ($key in $aliases.Keys) {
            $uv=$atlas.icons.($aliases[$key])
            if (-not $uv) {throw "Missing theme icon for $key"}
            $rect=[Drawing.Rectangle]::new($uv.x,$uv.y,$uv.width,$uv.height)
            $art[$key]=$neutral.Clone($rect,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
        }
    } finally { $neutral.Dispose() }
} finally { $archive.Dispose() }
foreach ($key in $art.Keys) {
    if ($art[$key].Width -ne 60 -or $art[$key].Height -ne 60) {throw "Invalid theme dimensions for $key"}
}
$words = @(
    'BLUE','RED','NE','SE','SW',
    'NW','Security  /  K17','Infantry team (3)','Infantry squad (5)','Vapid Shuttle',
    'Infantry','Groups','Transport','Battle presets','UNITS',
    'Search units','No matching units','UP','Scroll catalogue','DN',
    'NEAREST DRIVER','NEAREST CAR','STAGE BATTLE','Choose a unit above','Shift to repeat','Resetting',
    'Deploying','Clear field first','At camera centre','Click ground to place',
    'ROOM VIEW','ABOARD','UNLOADING','BOARDING','ATTACKING',
    'MOVING','INSIDE','HOLSTERED','READY','MIXED',
    'DRIVE QUEUED','DRIVING','EMPTY','NO DRIVER','DRIVER READY',
    'MENU','MAP   T','GARRISON','CUSTOM','Squads ready',
    'RMB on clear road to drive','RESET','RESETTING','LIVE','DEPLOYING',
    'AUTO','SETUP','ROSTER','WASD    Fly     Shift    Fast','Wheel    Zoom to cursor',
    'MMB    Look around','R F    Tilt     Q E    Down / up','Home    Recenter     C    Focus','Shift C    Follow or orbit','1  2    Place Blue or Red',
    '0    Shuttle     3    Command','Drag    Select     RMB    Order','RMB / Esc    Cancel placing','U    Unload     T    Map','G    Group     Shift G    Split','Ctrl G    Scan or enter','4 - 9    Battle presets',
    'Hostiles fight on sight','Backspace    Reset field','Shift H    Hide interface','F2 / End    Exit RTS','CONTROLS',
    'ALL','NEXT','SHUTTLE','DRIVER','PASSENGER',
    'Finding a stopped driver','LOCATIONS','PIN','GO','SET FIELD',
    'SCOUT','WAYPOINT','BATTLE PRESETS','SQUAD','EXIT',
    'PICK CREW','BOARD VAN','G   GROUP','SHIFT G   SPLIT','RECENTER','HIDE UI','EXIT RTS','INFANTRY',
    'SELECTED','VAN','EDIT','CREW HP','HEALTH',
    'Searching for doors','Following   /   WASD to release','OVERHEAD','Click ground to place    /    RMB or Esc to cancel','ATTACK',
    'Click an enemy marker    /    Esc to cancel','BOARD','Click a friendly shuttle    /    Esc to cancel','Click a destination    /    Esc to cancel','CANCEL',
    'VEHICLE ORDERS','DRIVE','UNLOAD','Select infantry and right-click this shuttle','RMB road to drive    /    U to unload',
    'SQUAD ORDERS','UNIT ORDERS','MOVE','ATTACK MOVE','RMB to move or attack    /    Click ground to deselect',
    'FOCUS','RELEASE','FOLLOW','DEPLOYMENT','FREE CAMERA',
    'WASD   Fly    Q / E   Down / Up    Wheel   Zoom    MMB   Look','BATTLES','HELP','EDIT SHUTTLE','EDIT INFANTRY',
    'UNAVAILABLE','ENGINE','Off','On','Normal',
    'Cautious','Speed applies to the next drive','Park to change settings','FORMATION','Block',
    'Line','Column','Wedge','SPEED','Walk',
    'Run','APPLY','SHIFT H   EDITOR','WEST LAWN',
    'NORTH FIELD','MEADOW','MOTEL','Blue wins','Red wins',
    'Field clear','Squads ready - Space','3v3','5v5','10v10',
    '20v20','30v30','40v40','GROUND READY','LOADING TERRAIN',
    'STREAMING BUSY','NO GROUND    MOVE OR HOME','Group deployed','Movement updated','Choose a live enemy',
    'Choose clear ground','Choose a friendly shuttle','Check driver and seats','Terrain still loading',
    'Click a destination','Drive queued','Route blocked - unloading',
    'Click ground    /    Shift to repeat    /    RMB to cancel','Click or drag friendly infantry    /    Esc to cancel',
    'G to group    /    RMB to move','CLOSE','Reset first','Transport unavailable','STEEP GROUND','WATER    MOVE TO LAND'
)
# This legacy cell was measured after a rotated cursor glyph. Fix its
# width so GDI+ rounding cannot shift the other two captions on row one.
$travelHint='Camera only    /    Wait for terrain before placing    /    Simulation stays live'
# Extra labels keep the worst-case HUD to one sprite per static caption.
$words += @(
    'Green wins','Violet wins','Alliance wins','Truce','Draw','GREEN','VIOLET','FACTIONS',
    'SQUAD','Security','Police','SWAT','Mafia','Dealer','Cartel','K17','PD-90','FRA','Duke 556','M350','Goodwin',
    'FORM','LOADOUT','Room view    /    C to return','Blue and Red','MORE SIDES','BACK','ALL TEAMS','CAR','PARKED CAR',
    'DIPLOMACY','SPAWN TEMPLATE','APPEARANCE','BODY ARMOR','PRIMARY','Guard','Patrol','Assault','Support',
    '0%','25%','50%','75%','100%','ENGAGEMENT','Diplomacy','Free fire','Ally','Neutral','Enemy',
    'Applies to new infantry on this side','Formation changes move the squad immediately','Formation used on squad orders',
    'Attacks other RTS teams, including allies','Engage hostile teams only',
    'RELATIONSHIPS','Applies to both sides','Read only','Click beside an empty parked car    /    Esc to cancel',
    'MT KALAGA','PORT GELLHORN','AMBROSIA','KOWAACHOBEE','VICE CITY','AIRPORT','SOUTH COAST',
    'VICE KEYS','GAS STATION','QUARRY','TACTICAL MAP','CAMERA TRAVEL','REGIONS','BATTLEFIELDS',
    'HOME','GO TO PIN','NAVIGATION','Click to set a waypoint','Drag or WASD to pan','Wheel to zoom','T / Esc / RMB to close',
    'WORLD VIEW','CAMERA','M   GTA MAP','Set a waypoint in GTA','R   Return to RTS','O   Teleport to waypoint','TELEPORT TO WAYPOINT','GTA GPS','USE GTA GPS','CLEAR MARK','Location survey    /    Camera only    /    Simulation stays live','STOCK','GRID','ZOOM','DESTINATION',
    $travelHint,'Vehicle identity lost - reset',
    'HIJACK','HIJACKING','Taking driver seat','Click a car or choose a nearby target','Car locked','Car unavailable','Choose an empty car','Click directly on a car','Choose a stopped car','Teams updated','Template saved','No clear formation',
    'POLICE','Rampage','RAMPAGE','Targets nearby civilians, police and other teams','Armor unavailable',
    'No enemies','Wait for placement','Crossing in progress','Select two or more soldiers','Squad disbanded'
)
$words += @(
    'Patrol detail (3)','Raid team (5)','Street crew (5)','2 Police + 1 SWAT','3 SWAT + 2 Police','2 Mafia + 2 Cartel + 1 Dealer',
    'Checking interior','Scanning nearby doors','Door locked','No street entrance','Room unavailable',
    'Inside    /    Exit to leave','Walk-in route    /    Garrison','Door found    /    Garrison',
    'Stopping and unloading','Waiting for crew    /    U to cancel','Boarding    /    RMB to queue drive','Crew on foot - reissue drive'
)
$words += @(
    'Park ranger','Trail ranger','Bodyguard','Bank guard','Kingfisher','Crew guard',
    'Rangers','Kingfishers','Search Rangers','Search Kingfishers','Search groups',
    'SWAT pair (2)','VIP escort (3)','Bank detail (4)','Mafia escort (3)','Cartel squad (4)',
    'Lookouts (2)','Ranger pair (2)','Trail patrol (4)','River crew (4)','River patrol (3)',
    '2 SWAT','2 Bodyguards + 1 Security','2 Bank guards + 2 Security','2 Mafia + 1 Bodyguard','4 Cartel',
    '2 Dealers','2 Park rangers','2 Park + 2 Trail rangers','2 Kingfishers + 2 Guards','2 Kingfishers + 1 Guard',
    'PRESETS','SAVED','BUILD','SQUAD BUILDER','MEMBERS','SAVE AS','SAVE','REPLACE','Squad saved',
    'Alpha','Bravo','Charlie','SIZE','No saved squads','No matching groups','Build a squad to save it here',
    'Choose a group above','Edit a copy. Deployed troops keep their kit.','Saved until script reload',
    'Select again to replace','MEMBER','Custom squad','No matching modules','Choose a preset above'
)
$words += @(0..99 | ForEach-Object { '{0:D2}' -f $_ })
$symbols = @('dot1','dot2','dot3','dot4','sel1','sel2','sel3','sel4','car1','car2','car3','car4','down1','down2','down3','down4',
             'squad1','squad2','squad3','squad4','pickedsquad1','pickedsquad2','pickedsquad3','pickedsquad4','ring','person','transport','building','eye','group',
             'pin','lens','collapse','right','battle','move','target','leave','placecursor','arrow','cross','squad','hold','follow','board','drive')
# Keep the section headings in the gap beside the second row of icons.
$headings=@('CATALOGUE','TEAMS','GROUPS','MODULES','FACTION','All factions')
$extra=@(
    'PERSONNEL','VEHICLES','Armor varies by model','Search modules','Search vehicles',
    'Search Police','Search Security','Search Mafia','Search Cartel','Search Dealer',
    'Up to 6 seats','PLACE ON:','PLACE UNIT','PLACE VAN','PLACE GROUP','HOLD','HOLDING','SPLIT','MORE',
    ',  /  .     Switch teams','Loading destination','Ground unavailable - retry','Kits repeat to fill each team'
)
$bmp=[System.Drawing.Bitmap]::new(2048,2048)
$g=[System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::Transparent)
$g.SmoothingMode='AntiAlias'
$g.TextRenderingHint='AntiAliasGridFit'
$font=[System.Drawing.Font]::new('Segoe UI',29,[System.Drawing.FontStyle]::Bold,[System.Drawing.GraphicsUnit]::Pixel)
$ink=[System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(238,9,19,28))
$mint=[System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb(255,255,204,87),5)
$paper=[System.Drawing.Brushes]::White
$icons=[ordered]@{}
$keys=[System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
$fmt=[System.Drawing.StringFormat]::GenericTypographic
$layout=[System.Collections.Generic.List[string]]::new()
$layout.Add('-- Generated by native/build-hud.ps1. Pixel bounds inside rts_symbols.png.')
$layout.Add('return {')
$x=4
$y=4
$row=0
# Fit long captions first, then fill the remaining space with short ones.
# Keep 60px icons in their original cells. Use 5px horizontal and
# 2px vertical gutters for the 40px labels. Draw at y=-4 to retain descenders.
$lines = [System.Collections.Generic.List[object]]::new()
$captions = $words | Select-Object -Unique | ForEach-Object {
    [PSCustomObject]@{Label=$_; Width=[int][math]::Ceiling($g.MeasureString($_,$font,1850,$fmt).Width)+6}
} | Sort-Object -Property @{Expression='Width';Descending=$true},Label -CaseSensitive
foreach ($caption in $captions) {
    $line = $null
    foreach ($candidate in $lines) {
        if ($candidate.Used+$caption.Width+5 -le 2048) { $line=$candidate; break }
    }
    if (-not $line) {
        $line=[PSCustomObject]@{Used=4; Labels=[System.Collections.Generic.List[string]]::new()}
        $lines.Add($line)
    }
    $line.Used+=$caption.Width+5
    $line.Labels.Add($caption.Label)
}
$ordered = @($lines | ForEach-Object { $_.Labels })
foreach($text in @($symbols+$headings+$ordered+$extra)) {
    if (-not $keys.Add($text)) {throw "Duplicate HUD key $text"}
    if ($text -ceq $ordered[0] -and $x -gt 4) { $x=4; $y+=$row+5; $row=0 }
    $icon = $symbols -ccontains $text
    $width = if ($icon) {60} elseif ($text -ceq $travelHint) {1025} else {[int][math]::Ceiling($g.MeasureString($text,$font,1850,$fmt).Width)+6}
    $height=if ($icon) {60} else {40}
    if ($x+$width+5 -gt 2048) { $x=4; $y+=$row+$(if ($row -eq 60) {5} else {2}); $row=0 }
    $row=[math]::Max($row,$height)
    if ($y+$height+2 -gt 2048) {throw "Atlas overflow at $text"}
    $g.ResetTransform()
    $g.TranslateTransform($x,$y)
    if ($icon) { $icons[$text]=[Drawing.Rectangle]::new($x,$y,60,60) }
    if (-not $icon) {
        $g.DrawString($text,$font,$paper,3.0,-4.0,$fmt)
    } elseif (-not $art.ContainsKey($text)) {
        if ($text -cnotmatch '^(dot|sel|car)[34]$|^(down|squad|pickedsquad)[1234]$') {
            throw "No artwork for $text"
        }
        $team=switch ($text.Substring($text.Length-1)) {
            '1' {[System.Drawing.Color]::FromArgb(255,74,165,232)}
            '2' {[System.Drawing.Color]::FromArgb(255,226,99,88)}
            '3' {[System.Drawing.Color]::FromArgb(255,94,217,122)}
            '4' {[System.Drawing.Color]::FromArgb(255,199,145,255)}
        }
        $rim=[System.Drawing.Pen]::new($team,4)
        $paint=[System.Drawing.SolidBrush]::new($team)
        if ($text.Contains('squad')) {
            $g.FillRectangle($ink,3,8,54,43)
            $g.DrawRectangle($rim,6,11,48,37)
            if ($text.StartsWith('picked')) {$g.DrawRectangle($mint,2,7,56,45)}
            foreach ($cx in 20,30,40) {$g.FillRectangle($paint,$cx-3,2,6,8)}
        } else {
            $g.FillEllipse($ink,4,4,52,52)
            $g.DrawEllipse($rim,9,9,42,42)
            if ($text.StartsWith('sel')) {$g.DrawEllipse($mint,3,3,54,54)}
            if ($text.StartsWith('down')) {
                $g.FillRectangle($paper,16,26,28,8)
                $g.FillRectangle($paper,26,16,8,28)
            } elseif ($text.StartsWith('car')) {
                $g.FillRectangle($paint,17,25,26,10)
                $g.FillRectangle($paint,21,20,18,5)
                $g.FillEllipse($paper,20,34,6,6)
                $g.FillEllipse($paper,34,34,6,6)
            } else {
                $g.FillEllipse($paper,24,17,12,12)
                $g.FillPie($paint,18,30,24,18,180,180)
            }
        }
        $rim.Dispose()
        $paint.Dispose()
    }
    $layout.Add(('    ["{0}"]={{{1},{2},{3},{4}}},' -f $text,$x,$y,$width,$height))
    $x+=$width+$(if ($icon -or $headings -ccontains $text) {8} else {5})
}
$layout.Add('}')
$g.Dispose()
$font.Dispose()
$ink.Dispose()
$mint.Dispose()
$fmt.Dispose()
# Copy the original RGBA pixels, including soft edges. Drawing an image
# through GDI+ can round semitransparent colours during alpha blending.
foreach ($key in $art.Keys) {
    $source=$art[$key]
    $rect=$icons[$key]
    if (-not $rect) {throw "Missing atlas cell for $key"}
    for ($j=0;$j -lt 60;$j++) {
        for ($i=0;$i -lt 60;$i++) {
            $bmp.SetPixel($rect.X+$i,$rect.Y+$j,$source.GetPixel($i,$j))
        }
    }
    $source.Dispose()
}

# The overlay image API has no crop argument. Generate each icon from
# the packed atlas so its standalone silhouette and tint are identical.
$iconDir=Join-Path $target 'rts_icons'
[void][IO.Directory]::CreateDirectory($iconDir)
foreach ($key in $icons.Keys) {
    $cell=$bmp.Clone($icons[$key],[Drawing.Imaging.PixelFormat]::Format32bppArgb)
    try {
        $cell.Save((Join-Path $iconDir ($key+'.png')),[Drawing.Imaging.ImageFormat]::Png)
    } finally { $cell.Dispose() }
}
$bmp.Save((Join-Path $target 'rts_symbols.png'),[System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
[System.IO.File]::WriteAllLines((Join-Path $target 'rts_symbols.luau'),$layout,[System.Text.UTF8Encoding]::new($false))
"Packed $($layout.Count-3) HUD labels and symbols, $($y+$row) of 2048 rows"

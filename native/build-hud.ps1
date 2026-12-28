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
    cmd_stop='hold'; cmd_hold='stop'; cmd_patrol='rotate'; cmd_form='formation'; cmd_fire='commander'
    nav_menu='menu'; nav_map='locations'; nav_teams='commander'; nav_units='units'; vent='vehicle'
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
    'NW','Infantry team (3)','Infantry squad (5)','Vapid Shuttle',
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
    '0    Shuttle     3    Command','Drag    Select     RMB    Order','RMB / Esc    Cancel placing','U    Unload     T    Map','G    Form squad     Shift G    Disband','Ctrl G    Scan or enter','4 - 9    Battle presets',
    'Hostiles fight on sight','Backspace    Reset field','Shift H    Hide interface','F2 / End    Exit RTS','CONTROLS',
    'ALL','NEXT','SHUTTLE','DRIVER','PASSENGER',
    'Finding a stopped driver','LOCATIONS','PIN','GO','SET FIELD',
    'SCOUT','WAYPOINT','BATTLE PRESETS','SQUAD','EXIT',
    'PICK CREW','BOARD VAN','G   GROUP','SHIFT G   SPLIT','RECENTER','HIDE UI','EXIT RTS','INFANTRY',
    'SELECTED','VAN','EDIT','CREW HP','HEALTH',
    'Searching for doors','Following   /   WASD to release','OVERHEAD','ATTACK',
    'BOARD','CANCEL',
    'VEHICLE ORDERS','DRIVE','UNLOAD','Select infantry and right-click this shuttle','RMB road to drive    /    U to unload',
    'SQUAD ORDERS','UNIT ORDERS','MOVE','ATTACK MOVE',
    'FOCUS','RELEASE','FOLLOW','DEPLOYMENT','FREE CAMERA',
    'BATTLES','HELP','EDIT SHUTTLE','EDIT INFANTRY',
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
    'CLOSE','Reset first','Transport unavailable','STEEP GROUND','WATER    MOVE TO LAND'
)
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
    'RELATIONSHIPS','Applies to both sides','Read only',
    'MT KALAGA','PORT GELLHORN','AMBROSIA','KOWAACHOBEE','VICE CITY','AIRPORT','SOUTH COAST',
    'VICE KEYS','GAS STATION','QUARRY','TACTICAL MAP','CAMERA TRAVEL','REGIONS','BATTLEFIELDS',
    'HOME','GO TO PIN','NAVIGATION','Click to set a waypoint','Drag or WASD to pan','Wheel to zoom','T / Esc / RMB to close',
    'WORLD VIEW','CAMERA','M   GTA MAP','Set a waypoint in GTA','R   Return to RTS','O   Teleport to waypoint','TELEPORT TO WAYPOINT','GTA GPS','USE GTA GPS','CLEAR MARK','Location survey    /    Camera only    /    Simulation stays live','STOCK','GRID','ZOOM','DESTINATION',
    $travelHint,'Vehicle identity lost - reset',
    'HIJACK','HIJACKING','Taking driver seat','Car locked','Car unavailable','Choose an empty car','Click directly on a car','Choose a stopped car','Teams updated','Template saved','No clear formation',
    'POLICE','Rampage','RAMPAGE','Targets nearby civilians, police and other teams','Armor unavailable',
    'No enemies','Wait for placement','Crossing in progress','Select two or more soldiers','Squad disbanded'
)
$words += @(
    'Patrol detail (3)','Raid team (5)','Street crew (5)','2 Police + 1 SWAT','3 SWAT + 2 Police',
    'Checking interior','Scanning nearby doors','Door locked','No street entrance','Room unavailable',
    'Inside    /    Exit to leave','Walk-in route    /    Garrison','Door found    /    Garrison',
    'Stopping and unloading','Waiting for crew    /    U to cancel','Boarding    /    RMB to queue drive','Crew on foot - reissue drive'
)
$words += @(
    'Park ranger','Trail ranger','Bodyguard','Bank guard','Kingfisher','Crew guard',
    'Rangers','Kingfishers','Search Rangers','Search Kingfishers','Search groups',
    'SWAT pair (2)','VIP escort (3)','Bank detail (4)','Mafia escort (3)','Cartel squad (4)',
    'Lookouts (2)','Ranger pair (2)','Trail patrol (4)','River crew (4)','River patrol (3)',
    '2 SWAT','4 Cartel',
    '2 Dealers','2 Park rangers',
    'PRESETS','SAVED','BUILD','SQUAD BUILDER','MEMBERS','SAVE AS','SAVE','REPLACE','Squad saved',
    'Alpha','Bravo','Charlie','SIZE','No saved squads','No matching groups','Build a squad to save it here',
    'Choose a group above','Edit a copy. Deployed troops keep their kit.',
    'Select again to replace','MEMBER','Custom squad','No matching modules','Choose a preset above'
)
$words += @(0..99 | ForEach-Object { '{0:D2}' -f $_ })
$symbols = @('dot1','dot2','dot3','dot4','sel1','sel2','sel3','sel4','car1','car2','car3','car4','down1','down2','down3','down4',
             'squad1','squad2','squad3','squad4','pickedsquad1','pickedsquad2','pickedsquad3','pickedsquad4','ring','person','transport','building','eye','group',
             'pin','lens','collapse','right','battle','move','target','leave','placecursor','arrow','cross','squad','hold','follow','board','drive')
# Keep the section headings in the gap beside the second row of icons.
$symbols += @('cmd_stop','cmd_hold','cmd_patrol','cmd_form','cmd_fire','nav_menu','nav_map','nav_teams','nav_units','vent')
$headings=@('CATALOGUE','TEAMS','GROUPS','MODULES','FACTION','All factions')
$extra=@(
    'PERSONNEL','VEHICLES','Armor varies by model','Search modules','Search vehicles',
    'Search Police','Search Security','Search Mafia','Search Cartel','Search Dealer',
    'Up to 6 seats','PLACE ON:','PLACE UNIT','PLACE VAN','PLACE GROUP','HOLD','HOLDING','SPLIT','MORE',
    ',  /  .     Switch teams','Loading destination','Ground unavailable - retry','Kits repeat to fill each team'
)
$words += @(
    'Attack Move','Stop    X','Hold position','Patrol    Z','Follow camera','Formation','Vehicle orders','Fire at will','Hold fire','Return fire','Mixed fire modes',
    'Seek & Destroy','Remove control group assignments','Assign next free control group','Location pinned',
    'Blocked slots - deployed','Deployed','Deployment under fire -','Deploying','Hold','Stop','saved','selected','cleared',
    'attack','Move','Attack','Queued','READY','on foot','wait','Assignments removed','Group unavailable','No assignments',
    'Infantry squad','(5)','(3)','Kits repeat','Click name to edit','NAME','Enter to finish   Esc to undo',
    'MAP','COMMAND TEAMS','SWITCH TEAMS','2 SIDES','3 SIDES','4 SIDES','SQUAD INFO','CONTEXTUAL','LIVE','STOPPED','WAITING',
    'VERIFYING','STOPPING','PATROL','READY','HOLD','VIEW','TEAMS','DEVELOPER TOOLS','DIAGNOSTICS','STRESS TEST',
    'QUICK BATTLE','CUSTOM BATTLE','Quick Battle','Custom Battle','CONFIGURE','START BATTLE','TEAM SIZE','BATTLE SIZE',
    'MATCHUP','TWO TEAMS','THREE TEAMS','FOUR TEAMS','2 TEAMS','3 TEAMS','4 TEAMS','BACK','GAME MAP','GPS','PIN HERE','GO TO PIN',
    'Roster','DIPLOMACY','SQUADS','ALL UNITS','ALL SIDES','SHOW UI','SETUP','LOCKED','MIXED','FOLLOWING','HOLDING','HOLD POSITION',
    'FOLLOW CAMERA','ACTIVE TEAM','PATROL','CAMERA','CAMERA CONTROLS','BATTLE TESTS','PLACE','DRIVE','FOOT','GROUP','None','MOVE',
    'REPLACE','REMOVE','INSIDE','OUTSIDE','NO SELECTION','COMBAT','UNIT','EDIT','CLEAR','POINTS','SAVED SQUADS','STOCK','DETAILS','SELECTED',
    'TEAM','ORDER','PATROL','ATTACK','MOVE','Block','Column','Wedge','Line','Block formation','Line formation','Column formation','Wedge formation',
    'BLOCK FORMATION','LINE FORMATION','COLUMN FORMATION','WEDGE FORMATION','MIXED FORMATION','SELECTED','NO ORDERS','SET FIELD','FREE FIRE',
    'RMB ground to move or enemy to attack','Shift + click to queue','Esc to cancel','Ctrl / Shift + 1-9    Set / recall',
    'Ctrl + Shift + 1-9    Clear','Shift + click    Queue','X    Stop      Z    Patrol','Shift RMB    Queue',
    'Deploying','Choose clear ground','Click ground to place','Click ground to order','Controls','Select infantry and right-click this shuttle',
    'Drive queued','Checking stop','Checking vehicle control','Waiting for road collision','Approaching locked car','Trying locked door',
    'Aim at a stopped car','Click near a parked car','Click a friendly shuttle','Select crew','Click ground to patrol','Loading destination',
    'VAPID SHUTTLE','SECURITY','POLICE','MAFIA','DEALER','CARTEL','PARK RANGER','TRAIL RANGER','BODYGUARD',
    'BANK GUARD','KINGFISHER','CREW GUARD','ALPHA','BRAVO','CHARLIE','DELTA','ECHO','FOXTROT','GOLF','HOTEL','INDIA',
    'GROUND READY','CHECKING','UNAVAILABLE','Alpha','Bravo','Charlie','Delta','Echo','Foxtrot','Golf','Hotel','India','Unnamed squad',
    'No matching units','No matching groups','No matching modules','Click ground','Click ground to place','Field clear','Group deployed',
    'Tactical map','Standard presets','Team lineups','Individual personnel','2 teams','3 teams','4 teams','READY','UNAVAILABLE',
    'SQUAD BUILDER','ON FOOT','SAVED SQUAD','VERSION','/','+','-','X','...','ATK MOVE','SEEK','FIRE','VEHICLE','STOP','FORMATION','CANCEL'
)
$words += @(0..9 | ForEach-Object { "$_" })
$words += @(1..10 | ForEach-Object { "+$_" })
$regular = @(
    'Individual personnel','Up to 6 seats','Transport','K17','PD-90','FRA','Duke 556','M350','Goodwin',
    'All factions','Police','Mafia','Security','Cartel','Dealer','Rangers','Kingfishers',
    'Search units','Search groups','Search vehicles','Search modules','Search Police','Search Security','Search Mafia',
    'Search Cartel','Search Dealer','Search Rangers','Search Kingfishers','SWITCH TEAMS','SQUAD INFO','CONTEXTUAL',
    '2 SIDES','3 SIDES','4 SIDES','FREE FIRE','DIPLOMACY','LIVE','READY','MIXED','MOVING','STOPPED','ATTACKING',
    'ATTACK MOVE','HOLDING','BOARDING','UNLOADING','BLOCK FORMATION','LINE FORMATION','COLUMN FORMATION','WEDGE FORMATION',
    'MIXED FORMATION','BLUE','RED','GREEN','VIOLET','Security','Police','SWAT','Dealer','K17','PD-90',
    'Standard presets','Team lineups','Kits repeat to fill each team','Blue and Red','At camera centre','Clear field first',
    '2 Police + 1 SWAT','3 SWAT + 2 Police','2 Mafia + 2 Cartel + 1 Dealer','2 SWAT','2 Bodyguards + 1 Security',
    '2 Bank guards + 2 Security','2 Mafia + 1 Bodyguard','4 Cartel','2 Dealers','2 Park rangers','2 Park + 2 Trail rangers',
    '2 Kingfishers + 2 Guards','2 Kingfishers + 1 Guard','Units','Groups','Modules','Presets','Saved','Vehicles',
    'Block','Line','Column','Wedge','Field clear','Click ground to place','Click ground to order','Shift + click to queue',
    'Selected','UNITS','GROUPS','MODULES','SAVED','No saved squads','No matching groups','No matching modules','No matching units',
    'Choose a group above','Choose a unit above','Choose a preset above','Build a squad to save it here','Click a destination',
    'Garrison','Vehicle','Battle presets','Vapid Shuttle','Occupants','1','2','3','4','5','6','7','8','9','...','/','+','-'
)

# Pack the glyphs used by names / live data as well as one-piece static
# captions. The overlay has no UVs and uses the same individual glyphs.
$em=18
$height=25
$fmt=[Drawing.StringFormat]::GenericTypographic
$fmt.FormatFlags=$fmt.FormatFlags -bor [Drawing.StringFormatFlags]::MeasureTrailingSpaces
$bmp=[System.Drawing.Bitmap]::new(2048,2048)
$g=[System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::Transparent)
$g.SmoothingMode='AntiAlias'
$g.TextRenderingHint='AntiAlias'
$ink=[Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(238,9,19,28))
$mint=[Drawing.Pen]::new([Drawing.Color]::FromArgb(255,255,204,87),5)
$paper=[Drawing.Brushes]::White
$icons=[ordered]@{}
$keys=[System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
$layout=[System.Collections.Generic.List[string]]::new()
$layout.Add('-- Generated by native/build-hud.ps1. Pixel bounds in rts_symbols.png, optional Inter advance at 18px.')
$layout.Add('return {')
$cursor=@{x=3;y=3;row=0}

function Add-HudCell([string]$key,[int]$width,[int]$high,[bool]$standalone,[int]$advance=0) {
    if (-not $keys.Add($key)) {throw "Duplicate HUD key $key"}
    if ($cursor.x+$width+3 -gt 2048) {
        $cursor.x=3
        $cursor.y+=$cursor.row+3
        $cursor.row=0
    }
    $x=$cursor.x; $y=$cursor.y
    if ($y+$high+3 -gt 2048) {throw "Atlas overflow at $key ($y)"}
    $cursor.row=[math]::Max([int]$cursor.row,$high)
    $cursor.x+=$width+3
    $g.ResetTransform()
    $g.TranslateTransform($x,$y)
    if ($standalone) {$icons[$key]=[Drawing.Rectangle]::new($x,$y,$width,$high)}
    $metric=if ($advance -gt 0) {",$advance"} else {''}
    $layout.Add(('    ["{0}"]={{{1},{2},{3},{4}{5}}},' -f $key,$x,$y,$width,$high,$metric))
}

function Write-InterCells {
    $captions=[System.Collections.Generic.List[object]]::new()
    $labels=[System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
    foreach ($bold in $true,$false) {
        $face=if ($bold) {$boldFace} else {$regularFace}
        $prefix=if ($bold) {''} else {'~'}
        $entries=if ($bold) {$words+$headings+$extra} else {$regular}
        foreach ($label in $entries) {
            if (-not $labels.Add($prefix+$label)) {continue}
            $captions.Add(@{Key=$prefix+$label;Text=$label;Font=$face;Standalone=$false})
        }
        foreach ($code in 32..126) {
            $key=if ($bold) {"gb$code"} else {"gr$code"}
            $captions.Add(@{Key=$key;Text=[string][char]$code;Font=$face;Standalone=($code -ne 32)})
        }
    }
    foreach ($entry in $captions) {
        $entry.Advance=[math]::Max(1,[int][math]::Round($g.MeasureString($entry.Text,$entry.Font,1900,$fmt).Width*100))
        $entry.Width=[int][math]::Ceiling($entry.Advance/100)+4
    }
    # Width-first ordering keeps glyphs off the edges of the texture.
    foreach ($entry in ($captions | Sort-Object -Property @{Expression={$_.Width};Descending=$true},@{Expression={$_.Key}} -CaseSensitive)) {
        Add-HudCell $entry.Key $entry.Width $height $entry.Standalone $entry.Advance
        $g.DrawString($entry.Text,$entry.Font,$paper,2.0,1.0,$fmt)
    }
}
$payload = python (Join-Path $PSScriptRoot 'unpack-inter.py')
if ($LASTEXITCODE -ne 0) {throw 'Could not extract embedded Inter'}
$collection = [Drawing.Text.PrivateFontCollection]::new()
$allocated = @()
try {
    foreach ($face in ($payload | ConvertFrom-Json)) {
        $bytes = [Convert]::FromBase64String($face)
        $ptr = [Runtime.InteropServices.Marshal]::AllocCoTaskMem($bytes.Length)
        $allocated += $ptr
        [Runtime.InteropServices.Marshal]::Copy($bytes,0,$ptr,$bytes.Length)
        $collection.AddMemoryFont($ptr,$bytes.Length)
    }
    $family = $collection.Families | Where-Object Name -CEQ 'RTS Inter'
    if (-not $family -or -not $family.IsStyleAvailable('Regular') -or -not $family.IsStyleAvailable('Bold')) {
        throw 'Inter Regular and Bold are required'
    }
    $boldFace=[Drawing.Font]::new($family,$em,'Bold','Pixel')
    $regularFace=[Drawing.Font]::new($family,$em,'Regular','Pixel')
    . (Join-Path $PSScriptRoot 'carbon-art.ps1')
    Write-CarbonArt
    foreach ($text in $symbols) {
        Add-HudCell $text 60 60 $true
        if (-not $art.ContainsKey($text)) {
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
    }
    Write-InterCells
    $g.Flush()
    . (Join-Path $PSScriptRoot 'carbon-panels.ps1')
    Write-CarbonPlates
    $boldFace.Dispose()
    $regularFace.Dispose()
} finally {
    $collection.Dispose()
    foreach ($ptr in $allocated) {[Runtime.InteropServices.Marshal]::FreeCoTaskMem($ptr)}
}
$layout.Add('}')
$g.Dispose()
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
"Packed $($layout.Count-3) HUD labels and symbols, $($cursor.y+$cursor.row) of 2048 rows"

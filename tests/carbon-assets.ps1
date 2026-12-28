# Offline asset contract. No game installation, fonts or third-party modules.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$root=Join-Path $PSScriptRoot '..'
$lib=Join-Path $root 'scripts\lib'
$design=Get-Item -LiteralPath (Join-Path $root 'docs\ui-preview\phase-5-bottom-left\GTA_RTS_Carbon_Compact_Orders.html')
if ($design.Length -ne 544064 -or (Get-FileHash -LiteralPath $design.FullName).Hash -ne 'f8ff901c2674956d39ef806f7091061cdb91993f53a9d4b7907ab693ca167e31') {
    throw 'Unexpected Carbon HTML'
}
$bounds=[Collections.Generic.Dictionary[string,Drawing.Rectangle]]::new([StringComparer]::Ordinal)
$images=@{}
foreach ($name in 'symbols','panels') {
    $sheet=[Drawing.Bitmap]::new((Join-Path $lib "rts_$name.png"))
    if ($sheet.Width -ne 2048 -or $sheet.Height -ne 2048) {throw "Unexpected $name atlas size"}
    $images[$name]=$sheet
}
try {
    foreach ($row in (Get-Content -LiteralPath (Join-Path $lib 'rts_symbols.luau'))) {
        if ($row -notmatch '^\s*\["([^"]+)"\]=\{(\d+),(\d+),(\d+),(\d+)(?:,\d+)?\},$') {
            if ($row -match '^\s*\[') {throw "Unrecognized cell $row"}
            continue
        }
        $rect=[Drawing.Rectangle]::new([int]$Matches[2],[int]$Matches[3],[int]$Matches[4],[int]$Matches[5])
        if ($rect.Width -le 0 -or $rect.Height -le 0 -or $rect.Right -gt 2048 -or $rect.Bottom -gt 2048) {
            throw "Clipped cell $row"
        }
        $bounds.Add($Matches[1],$rect)
    }
    $total=0
    foreach ($file in (Get-ChildItem -LiteralPath (Join-Path $lib 'rts_icons') -File -Filter '*.png')) {
        $key=$file.BaseName
        if (-not $bounds.ContainsKey($key) -or $key.StartsWith('p_')) {throw "Unused overlay cell $key"}
        $rect=$bounds[$key]
        $overlay=[Drawing.Bitmap]::new($file.FullName)
        try {
            if ($overlay.Width -ne $rect.Width -or $overlay.Height -ne $rect.Height) {throw "Overlay dimensions $key"}
            # Compare decoded RGBA, independent of PNG metadata or compressor.
            for ($y=0;$y -lt $rect.Height;$y++) {
                for ($x=0;$x -lt $rect.Width;$x++) {
                    $pixel=$images.symbols.GetPixel($rect.X+$x,$rect.Y+$y).ToArgb()
                    if ($overlay.GetPixel($x,$y).ToArgb() -ne $pixel) {throw "Overlay mismatch $key at $x,$y"}
                }
            }
        } finally {$overlay.Dispose()}
        $total++
    }
    foreach ($key in $bounds.Keys) {
        if ($key -cmatch '^(?:g[br]\d+|cmd_\w+|mark\d_\w+|shield\d_\w+|nav_\w+)$' -and $key -notin 'gb32','gr32' -and
            -not (Test-Path -LiteralPath (Join-Path $lib "rts_icons\$key.png"))) {throw "Missing overlay cell $key"}
    }
    foreach ($state in 'idle','hot') {
        foreach ($mode in 'seek','fire','holdfire','returnfire','mixedfire') {
            $key="cmd_${mode}_$state"
            $rect=$bounds[$key]
            $tint=switch ($mode) {'holdfire' {'8dd59c'} 'returnfire' {'edc27c'} 'mixedfire' {'edc27c'} default {'ff8582'}}
            if ($rect.Width -ne 106 -or $rect.Height -ne 72 -or
                $images.symbols.GetPixel($rect.X+4,$rect.Y+68).Name -ne "ff$tint") {throw "Incorrect order art $key"}
        }
    }
    if ($total -ne 425) {throw "Expected 425 standalone cells, found $total"}
    "PASS approved HTML, $($bounds.Count) bounded cells, both atlases and $total matching overlay PNGs"
} finally {
    foreach ($sheet in $images.Values) {$sheet.Dispose()}
}

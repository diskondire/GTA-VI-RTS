# Windows x64. Pass VISE's sdk/include, Microsoft.GameInput's native/include/v0
# and an output directory outside the game. Nothing here deploys the build.
param(
    [Parameter(Mandatory)][string]$ViseHeaders,
    [Parameter(Mandatory)][string]$GameInputHeaders,
    [Parameter(Mandatory)][string]$OutputDir,
    [string]$Zig = 'zig'
)
$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
$flags = @('cc','-std=c11','-target','x86_64-windows-gnu','-O2','-s','-Wall','-Wextra','-Werror',
    '-I',$ViseHeaders,'-I',$GameInputHeaders,'-luser32')
$test = Join-Path $OutputDir 'pointer-test.exe'
& $Zig @flags (Join-Path $PSScriptRoot '..\tests\pointer.c') -o $test
if ($LASTEXITCODE) {throw 'Pointer test build failed'}
& $test
if ($LASTEXITCODE) {throw 'Pointer test failed'}
$dll = Join-Path $OutputDir 'rts_pointer.dll'
& $Zig @flags -shared (Join-Path $PSScriptRoot 'rts_pointer.c') -o $dll
if ($LASTEXITCODE) {throw 'Pointer build failed'}
Copy-Item -LiteralPath $dll -Destination (Join-Path $OutputDir 'rts_pointer.asi') -Force
Get-FileHash -LiteralPath $dll

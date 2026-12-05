param(
    [Parameter(Mandatory=$true)][string]$Godot
)
$ErrorActionPreference = 'Stop'
$Godot = (Resolve-Path -LiteralPath $Godot).Path
$version = & $Godot --version
if ($LASTEXITCODE -ne 0 -or "$version" -notmatch '^4\.3\.stable') {
    throw "Godot 4.3 stable is required; found $version"
}
$project = $PSScriptRoot
$out = Join-Path $project 'exports'
New-Item -ItemType Directory -Force -Path $out | Out-Null
$exe = Join-Path $out 'DeadZoneLab.exe'
if (Test-Path -LiteralPath $exe) { Remove-Item -LiteralPath $exe }
& $Godot --headless --path $project --editor --import
if ($LASTEXITCODE -ne 0) { throw 'Godot import failed' }
& $Godot --headless --path $project --export-release 'Windows Desktop' $exe
if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $exe)) {
    throw 'Export failed. Install matching Godot 4.3 stable export templates.'
}
Get-FileHash -Algorithm SHA256 -LiteralPath $exe

param(
    [string]$Godot="$env:USERPROFILE\Documents\Godot\Godot_v4.7.2-stable_win64_console.exe",
    [switch]$WebOnly
)
$ErrorActionPreference='Stop'
Push-Location (Split-Path -Parent $PSScriptRoot)
$originalRoaming=$env:APPDATA
$originalLocal=$env:LOCALAPPDATA
try {
    if ($IsWindows -and (Test-Path -LiteralPath '.build/templates/web_nothreads_release.zip')) {
        $env:APPDATA="$PWD\.build\appdata"
        $env:LOCALAPPDATA="$PWD\.build\localdata"
        $folder=".build/appdata/Godot/export_templates/4.7.2.stable"
        New-Item -ItemType Directory -Force $folder,$env:LOCALAPPDATA | Out-Null
        foreach ($tpl in Get-ChildItem .build/templates -File) {
            if (!(Test-Path -LiteralPath (Join-Path $folder $tpl.Name))) {
                Copy-Item -LiteralPath $tpl.FullName -Destination $folder
            }
        }
    }
    New-Item -ItemType Directory -Force build/web/imjin-crush | Out-Null
    Set-Content -LiteralPath build/.gdignore -Value '' -Encoding ascii
    & $Godot --headless --import
    if ($LASTEXITCODE -ne 0) { throw 'Godot import failed' }

    $targets=@('Web')
    $packageArgs=@()
    if ($WebOnly) {
        $packageArgs+='--web-only'
    } else {
        New-Item -ItemType Directory -Force build/windows | Out-Null
        $targets+='Windows'
    }
    foreach ($target in $targets) {
        & $Godot --headless --export-release $target
        if ($LASTEXITCODE -ne 0) { throw "$target export failed" }
    }
    python tests/package.py @packageArgs
    if ($LASTEXITCODE -ne 0) { throw 'Web packaging failed' }
} finally {
    $env:APPDATA=$originalRoaming
    $env:LOCALAPPDATA=$originalLocal
    Pop-Location
}

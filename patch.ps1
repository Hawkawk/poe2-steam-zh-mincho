#Requires -Version 5.1
[CmdletBinding()]
param(
    [Parameter(Mandatory, Position = 0)]
    [ValidateSet('Verify', 'Install', 'Restore')]
    [string]$Mode,

    [Parameter(Mandatory)]
    [string]$GameDir,

    [string]$PatchDir,

    [string]$ConfigPath = (Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'My Games\Path of Exile 2\poe2_production_Config.ini')
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Confirm-Hash([string]$Path, [string]$Expected) {
    if ((Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -ne $Expected) {
        throw "SHA-256 mismatch: $Path"
    }
}

function Write-GameFile([string]$Source, [string]$Target, [string]$Expected) {
    $temporary = "$Target.zh-mincho.tmp"
    try {
        Copy-Item -LiteralPath $Source -Destination $temporary
        Confirm-Hash $temporary $Expected
        [IO.File]::Replace($temporary, $Target, [NullString]::Value)
        Confirm-Hash $Target $Expected
    }
    finally {
        if (Test-Path -LiteralPath $temporary) { Remove-Item -LiteralPath $temporary }
    }
}

function Read-GameLanguage([string]$Path) {
    $reader = [IO.StreamReader]::new($Path, [Text.UTF8Encoding]::new($false, $true), $true)
    try {
        $content = $reader.ReadToEnd()
        $encoding = $reader.CurrentEncoding
    }
    finally {
        $reader.Dispose()
    }
    $block = [regex]::Match($content, '(?ims)^\[LANGUAGE\][^\S\r\n]*\r?\n(?<body>.*?)(?=^\[|\z)')
    if (-not $block.Success) { throw "Cannot find the [LANGUAGE] section in $Path" }
    $body = $block.Groups['body']
    $entry = [regex]::Matches($body.Value, '(?im)^[^\S\r\n]*language[^\S\r\n]*=[^\S\r\n]*(?<value>[a-z0-9_-]+)[^\S\r\n]*\r?$')
    if ($entry.Count -ne 1) { throw "Expected a single language entry in $Path" }
    $value = $entry[0].Groups['value']
    [pscustomobject]@{ Text = $content; Encoding = $encoding; Value = $value.Value; Offset = ($body.Index + $value.Index) }
}

function Set-GameLanguage([string]$Path, [string]$Language) {
    $ini = Read-GameLanguage $Path
    if ($Language -eq $ini.Value) { return }
    $updated = $ini.Text.Remove($ini.Offset, $ini.Value.Length).Insert($ini.Offset, $Language)
    $temporary = "$Path.zh-mincho.tmp"
    try {
        [IO.File]::WriteAllText($temporary, $updated, $ini.Encoding)
        [IO.File]::Replace($temporary, $Path, [NullString]::Value)
    }
    finally {
        if (Test-Path -LiteralPath $temporary) { Remove-Item -LiteralPath $temporary }
    }
}

$spec = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'checksums.json') -Raw | ConvertFrom-Json
$game = (Get-Item -LiteralPath $GameDir).FullName
$common = Split-Path -Parent $game
$steamApps = Split-Path -Parent $common
if ((Split-Path -Leaf $common) -ne 'common' -or (Split-Path -Leaf $steamApps) -ne 'steamapps' -or
    -not (Test-Path -LiteralPath (Join-Path $game 'PathOfExileSteam.exe') -PathType Leaf)) {
    throw 'GameDir must point to the Windows Steam installation under steamapps\common.'
}
$manifestPath = Join-Path $steamApps "appmanifest_$($spec.appId).acf"
$manifest = Get-Content -LiteralPath $manifestPath -Raw
$app = [regex]::Match($manifest, '(?m)^\s*"appid"\s*"([^"]+)"').Groups[1].Value
$folder = [regex]::Match($manifest, '(?m)^\s*"installdir"\s*"([^"]+)"').Groups[1].Value
$build = [regex]::Match($manifest, '(?m)^\s*"buildid"\s*"([^"]+)"').Groups[1].Value
if ($app -ne $spec.appId -or $folder -ne (Split-Path -Leaf $game) -or $build -ne $spec.buildId) {
    throw "Unsupported Steam installation. Expected app $($spec.appId), build $($spec.buildId). Found app $app, build $build."
}
Write-Output "Steam app $app, build $build"

$bundles = Join-Path $game 'Bundles2'
$backup = Join-Path $bundles ".zh-mincho-backup-$build"
$patch = $null
if ($PatchDir) {
    $patch = (Get-Item -LiteralPath $PatchDir).FullName
    $nested = Join-Path $patch 'Bundles2'
    if (Test-Path -LiteralPath $nested -PathType Container) { $patch = $nested }
}
if ($Mode -eq 'Install' -and -not $patch) { throw 'Install requires -PatchDir.' }
if ($Mode -ne 'Verify') {
    $running = Get-Process -Name 'PathOfExileSteam', 'PathOfExile_x64Steam' -ErrorAction SilentlyContinue |
        Where-Object { -not $_.Path -or (Split-Path -Parent $_.Path) -eq $game }
    if ($running) { throw 'Exit Path of Exile before installing or restoring.' }
}

# Open an exclusive lock for mutations. Its name stays on disk so concurrent callers share it.
$lock = $null
try {
    if ($Mode -ne 'Verify') {
        $lockPath = Join-Path $bundles '.zh-mincho.lock'
        $lock = [IO.File]::Open($lockPath, 'OpenOrCreate', 'ReadWrite', 'None')
    }

    $installedCount = 0
    foreach ($file in $spec.files) {
        $target = Join-Path $bundles $file.name
        $actual = (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash
        if ($actual -eq $file.original) {
            Write-Output "$($file.name) original"
        }
        elseif ($actual -eq $file.patched) {
            $installedCount++
            Write-Output "$($file.name) patched"
        }
        else {
            throw "Unexpected game file: $target"
        }
        if ($patch) { Confirm-Hash (Join-Path $patch $file.name) $file.patched }
    }

    if ($Mode -eq 'Verify') {
        if ($installedCount -eq 1) { throw 'Only one file matches the patch. Restore or finish installing the matching pair.' }
        if ($patch) { Write-Output 'Patch files verified.' }
        if (Test-Path -LiteralPath $ConfigPath) {
            Write-Output "Game language $((Read-GameLanguage $ConfigPath).Value)"
        }
        if (Test-Path -LiteralPath $backup) { Write-Output "Backup: $backup" }
        return
    }

    $language = (Read-GameLanguage $ConfigPath).Value
    $backupLanguage = Join-Path $backup 'language.txt'
    if ($Mode -eq 'Install' -and -not (Test-Path -LiteralPath $backup)) {
        if ($installedCount) { throw 'Original backup is missing. Restore the original files with Steam before installing.' }
        $stage = "$backup.staging-$([guid]::NewGuid().ToString('N'))"
        New-Item -ItemType Directory -Path $stage | Out-Null
        foreach ($file in $spec.files) {
            $copy = Join-Path $stage $file.name
            Copy-Item -LiteralPath (Join-Path $bundles $file.name) -Destination $copy
            Confirm-Hash $copy $file.original
        }
        Set-Content -LiteralPath (Join-Path $stage 'language.txt') -Value $language -Encoding Ascii
        [IO.Directory]::Move($stage, $backup)
    }

    $originalLanguage = (Get-Content -LiteralPath $backupLanguage -Raw).Trim()
    if ($originalLanguage -notmatch '^[a-z0-9_-]+$') { throw "Invalid saved language: $backupLanguage" }
    foreach ($file in $spec.files) { Confirm-Hash (Join-Path $backup $file.name) $file.original }
    Write-Output "Backup: $backup"

    try {
        foreach ($file in $spec.files) {
            $target = Join-Path $bundles $file.name
            if ($Mode -eq 'Install') {
                Write-GameFile (Join-Path $patch $file.name) $target $file.patched
            }
            else {
                Write-GameFile (Join-Path $backup $file.name) $target $file.original
            }
        }
        if ($Mode -eq 'Install') { Set-GameLanguage $ConfigPath 'zh-TW' }
        elseif ($language -eq 'zh-TW') { Set-GameLanguage $ConfigPath $originalLanguage }
    }
    catch {
        if ($Mode -eq 'Install') {
            Write-Warning 'Installation failed. Restoring original files from backup.'
            foreach ($file in $spec.files) {
                Write-GameFile (Join-Path $backup $file.name) (Join-Path $bundles $file.name) $file.original
            }
            Set-GameLanguage $ConfigPath $originalLanguage
        }
        throw
    }
    Write-Output "$Mode complete. Game language $((Read-GameLanguage $ConfigPath).Value)"
}
finally {
    if ($lock) { $lock.Dispose() }
}

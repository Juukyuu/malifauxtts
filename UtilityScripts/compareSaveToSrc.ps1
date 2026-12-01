<#
.SYNOPSIS
    Compares the Lua modules bundled inside a TTS save against the files in src/.

.DESCRIPTION
    VS Code's "Save and Play" (Ctrl+Alt+S) rebuilds every require("...") from src/,
    so if a script was edited inside TTS, src/ is out of date and pushing will
    overwrite the newer in-game code. Run this before pushing to catch that.

    Every module found in the save is listed as:
        same            src/ matches the save
        DIFFERENT       src/ differs from the save
        MISSING in src  the save uses a module that src/ does not have
    A "VARIANT" line means two objects in the save carry different copies of the same module.

.PARAMETER SavePath
    The TTS save .json to read, e.g.
    "$env:USERPROFILE\Documents\My Games\Tabletop Simulator\Saves\TS_Save_13328.json"

.PARAMETER SrcDir
    The src folder to compare against. Defaults to ..\src next to this script.

.PARAMETER OutDir
    Optional. If given, each module from the save is written here as <module>.lua,
    so you can diff it or copy it into src/.

.EXAMPLE
    .\UtilityScripts\compareSaveToSrc.ps1 -SavePath "$env:USERPROFILE\Documents\My Games\Tabletop Simulator\Saves\TS_AutoSave.json"

.EXAMPLE
    .\UtilityScripts\compareSaveToSrc.ps1 -SavePath .\2025_07_17\wip.json -OutDir .\save_modules
#>
param(
    [Parameter(Mandatory = $true)][string]$SavePath,
    [string]$SrcDir,
    [string]$OutDir
)

# Default src/ to the folder next to this script. Done here, not in param(),
# because Windows PowerShell 5.1 leaves $PSScriptRoot empty inside param().
if (-not $SrcDir) {
    $here = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
    $SrcDir = Join-Path $here '..\src'
}

$j = Get-Content $SavePath -Raw -Encoding UTF8 | ConvertFrom-Json

# Global script plus every top-level object's script.
$scripts = @()
$scripts += , @('Global', $j.LuaScript)
foreach ($o in $j.ObjectStates) {
    if ($o.LuaScript) { $scripts += , @("$($o.Nickname).$($o.GUID)", $o.LuaScript) }
}

# Pull each module body out of the luabundle wrapper.
$modules = @{}
$rx = [regex]'(?s)__bundle_register\("([^"]+)", function\(require, _LOADED, __bundle_register, __bundle_modules\)\r?\n(.*?)\r?\nend\)\r?\n(?=__bundle_register\(|return __bundle_require)'
foreach ($s in $scripts) {
    foreach ($m in $rx.Matches($s[1])) {
        $name = $m.Groups[1].Value
        if ($name -match '\.lua$' -or $name -match '\.[0-9a-f]{6}') { continue }  # per-object root stubs
        if (-not $modules.ContainsKey($name)) {
            $modules[$name] = @{ body = $m.Groups[2].Value; from = $s[0] }
        }
        elseif ($modules[$name].body -ne $m.Groups[2].Value) {
            Write-Output "VARIANT: $name differs between $($modules[$name].from) and $($s[0])"
        }
    }
}

$utf8NoBom = New-Object System.Text.UTF8Encoding $false
foreach ($name in ($modules.Keys | Sort-Object)) {
    if ($OutDir) {
        $out = Join-Path $OutDir ($name + '.lua')
        New-Item -ItemType Directory -Force (Split-Path $out) | Out-Null
        [IO.File]::WriteAllText($out, $modules[$name].body, $utf8NoBom)
    }

    $src = Join-Path $SrcDir ($name + '.lua')
    if (-not (Test-Path $src)) { $status = 'MISSING in src' }
    else {
        $a = ([IO.File]::ReadAllText($src)) -replace "`r`n", "`n"
        $b = $modules[$name].body -replace "`r`n", "`n"
        if ($a.TrimEnd() -eq $b.TrimEnd()) { $status = 'same' } else { $status = 'DIFFERENT' }
    }
    Write-Output ("{0,-45} {1,-16} (from {2})" -f $name, $status, $modules[$name].from)
}

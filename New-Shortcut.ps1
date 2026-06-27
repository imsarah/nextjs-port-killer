<#
.SYNOPSIS
    Creates a double-clickable "Port Killer.lnk" for PortKiller.ps1.

.DESCRIPTION
    Windows opens .ps1 files in an editor on double-click, so a shortcut is the
    cleanest way to launch the GUI (no console window, no execution-policy prompt).
    The shortcut is portable: it points at whatever folder this script lives in,
    so run it once after cloning. Shortcuts are git-ignored because they store an
    absolute path.

.PARAMETER Desktop
    Also place a copy of the shortcut on your Desktop.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\New-Shortcut.ps1
    powershell -ExecutionPolicy Bypass -File .\New-Shortcut.ps1 -Desktop
#>
[CmdletBinding()]
param([switch]$Desktop)

$scriptDir = $PSScriptRoot
$ps1 = Join-Path $scriptDir 'PortKiller.ps1'
if (-not (Test-Path $ps1)) { throw "PortKiller.ps1 was not found next to this script ($scriptDir)." }

$psExe = (Get-Command powershell.exe).Source

function New-Lnk {
    param([string]$Path)
    $ws = New-Object -ComObject WScript.Shell
    $s  = $ws.CreateShortcut($Path)
    $s.TargetPath       = $psExe
    $s.Arguments        = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$ps1`""
    $s.WorkingDirectory = $scriptDir
    $s.WindowStyle      = 7          # launch minimized -> no console flash
    $s.IconLocation     = "$psExe,0"
    $s.Description       = 'Next.js Port Killer'
    $s.Save()
    Write-Host "Created: $Path"
}

New-Lnk -Path (Join-Path $scriptDir 'Port Killer.lnk')
if ($Desktop) {
    New-Lnk -Path (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Port Killer.lnk')
}
Write-Host "Done. Double-click 'Port Killer.lnk' to launch the GUI."

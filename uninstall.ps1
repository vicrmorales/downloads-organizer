#Requires -Version 5.1
<#
.SYNOPSIS
    Stops Downloads Organizer and removes it from Windows startup.

.PARAMETER RemoveData
    Also deletes the installed program, your settings and the log.
    Organized folders inside Downloads are never touched.
#>
[CmdletBinding()]
param([switch]$RemoveData)

$ErrorActionPreference = 'Stop'

$module = Join-Path $PSScriptRoot 'src\DownloadsOrganizer.psm1'
if (-not (Test-Path -LiteralPath $module)) {
    $module = Join-Path $env:LOCALAPPDATA 'DownloadsOrganizer\app\DownloadsOrganizer.psm1'
}
Import-Module $module -Force

$dataDir  = Get-OrganizerDataPath
$shortcut = Join-Path ([Environment]::GetFolderPath('Startup')) 'Downloads Organizer.lnk'

# Read the language before the settings are deleted
$config = Get-OrganizerConfig -UserPath (Join-Path $dataDir 'config.psd1')
$text = (Get-OrganizerLocalization (Resolve-OrganizerLanguage $config.Language)).Messages

Stop-DownloadsOrganizer
if (Test-Path -LiteralPath $shortcut) { Remove-Item -LiteralPath $shortcut -Force }

Write-Host ''
Write-Host $text.UninstallDone -ForegroundColor Yellow

if ($RemoveData) {
    Start-Sleep -Milliseconds 500
    if (Test-Path -LiteralPath $dataDir) { Remove-Item -LiteralPath $dataDir -Recurse -Force }
    Write-Host $text.UninstallRemoved
}
else {
    Write-Host $text.UninstallKept
}

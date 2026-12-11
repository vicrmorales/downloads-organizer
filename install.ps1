#Requires -Version 5.1
<#
.SYNOPSIS
    Installs Downloads Organizer for the current user and starts it.

.DESCRIPTION
    Copies the program to %LOCALAPPDATA%\DownloadsOrganizer\app, creates the settings file if it
    does not exist yet, adds a shortcut to the Startup folder and starts the organizer.
    No administrator rights are needed. Running it again updates the program and keeps your settings.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

$source = Join-Path $PSScriptRoot 'src'
Import-Module (Join-Path $source 'DownloadsOrganizer.psm1') -Force

$dataDir    = Get-OrganizerDataPath
$appDir     = Join-Path $dataDir 'app'
$entry      = Join-Path $appDir 'Start-DownloadsOrganizer.ps1'
$userConfig = Join-Path $dataDir 'config.psd1'
$logFile    = Join-Path $dataDir 'log.txt'
$shortcut   = Join-Path ([Environment]::GetFolderPath('Startup')) 'Downloads Organizer.lnk'
$powershell = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$arguments  = "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$entry`""

# Stop the running version before replacing its files
Stop-DownloadsOrganizer
Start-Sleep -Milliseconds 500

# Copy the program
if (Test-Path -LiteralPath $appDir) { Remove-Item -LiteralPath $appDir -Recurse -Force }
[void][IO.Directory]::CreateDirectory($appDir)
Get-ChildItem -LiteralPath $source | Copy-Item -Destination $appDir -Recurse -Force
Get-ChildItem -LiteralPath $appDir -Recurse -File | Unblock-File

# User settings are created once and never overwritten
if (-not (Test-Path -LiteralPath $userConfig)) {
    Copy-Item -LiteralPath (Join-Path $source 'config.template.psd1') -Destination $userConfig
}

# Start with Windows
$shell = New-Object -ComObject WScript.Shell
$link = $shell.CreateShortcut($shortcut)
$link.TargetPath       = $powershell
$link.Arguments        = $arguments
$link.WorkingDirectory = $appDir
$link.WindowStyle      = 7
$link.Description      = 'Downloads Organizer'
$link.Save()

# Start now
Start-Process -FilePath $powershell -ArgumentList $arguments -WindowStyle Hidden

$config = Get-OrganizerConfig -UserPath $userConfig
$text = (Get-OrganizerLocalization (Resolve-OrganizerLanguage $config.Language)).Messages

Write-Host ''
Write-Host $text.InstallDone -ForegroundColor Green
Write-Host ($text.InstallAppPath -f $appDir)
Write-Host ($text.InstallConfigPath -f $userConfig)
Write-Host ($text.InstallLogPath -f $logFile)
Write-Host $text.InstallAutostart

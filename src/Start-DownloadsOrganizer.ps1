#Requires -Version 5.1
<#
.SYNOPSIS
    Organizes the Windows Downloads folder and keeps watching it.

.DESCRIPTION
    Moves firmware packages and executables into <Equipment>\<Version> folders, product photos
    into a photo bank, other images into Images and everything else into a folder per file type.

.PARAMETER Preview
    Shows where each file would go and exits. Nothing is moved.

.PARAMETER Once
    Organizes the folder once and exits.

.PARAMETER Language
    Overrides the Language setting: auto, en, pt-BR, es, zh-CN.

.PARAMETER ConfigPath
    User settings file. Default: %LOCALAPPDATA%\DownloadsOrganizer\config.psd1

.EXAMPLE
    .\Start-DownloadsOrganizer.ps1 -Preview

.EXAMPLE
    .\Start-DownloadsOrganizer.ps1 -Once -Language es
#>
[CmdletBinding()]
param(
    [switch]$Preview,
    [switch]$Once,
    [ValidateSet('auto', 'en', 'pt-BR', 'es', 'zh-CN')]
    [string]$Language,
    [string]$ConfigPath
)

Import-Module (Join-Path $PSScriptRoot 'DownloadsOrganizer.psm1') -Force

$arguments = @{}
if ($Preview)    { $arguments.Preview = $true }
if ($Once)       { $arguments.Once = $true }
if ($Language)   { $arguments.Language = $Language }
if ($ConfigPath) { $arguments.ConfigPath = $ConfigPath }

Start-DownloadsOrganizer @arguments

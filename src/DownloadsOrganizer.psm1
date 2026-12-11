#Requires -Version 5.1
<#
    Downloads Organizer core module.

    Watches the Windows Downloads folder and moves each new file to a folder that matches it:
      firmware packages   Firmware\<Equipment>\<major.minor>
      executables         Executables\<Product>\<major.minor>
      product photos      Product Photos
      other images        Images
      everything else     a folder per file type (Documents, Spreadsheets, ...)

    Folder names and messages follow the configured language (en, pt-BR, es, zh-CN).
#>

$script:ModuleRoot = $PSScriptRoot
$script:EntryScriptName = 'Start-DownloadsOrganizer.ps1'
$script:MutexName = 'Local\DownloadsOrganizer'

# "Setup_3.17.1", "Git-2.43.0", "Tool v8.12"
$script:ExecutableVersionPattern = '^(?<name>.*?)[\s._\-]*[vV]?(?<major>\d+)\.(?<minor>\d+)'
# Words removed from the end of an executable name before it becomes a folder name
$script:ExecutableNoiseSuffix = '([\s._\-]+(setup|installer|install|x64|x86|win64|win32|64-?bit|32-?bit|r|v))+$'
# " (1)", " (2)" added by browsers to repeated downloads
$script:BrowserCopySuffix = '\s*\(\d+\)$'

#region Settings and localization

function Get-OrganizerDataPath {
    <# .SYNOPSIS Folder that holds the installed program, user settings and log. #>
    [CmdletBinding()]
    [OutputType([string])]
    param()
    return (Join-Path $env:LOCALAPPDATA 'DownloadsOrganizer')
}

function Merge-Hashtable {
    <# .SYNOPSIS Copies Override into Base. Nested hashtables are merged key by key. #>
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [Parameter(Mandatory)][hashtable]$Base,
        [Parameter(Mandatory)][hashtable]$Override
    )
    foreach ($key in @($Override.Keys)) {
        if ($Base[$key] -is [hashtable] -and $Override[$key] -is [hashtable]) {
            foreach ($inner in @($Override[$key].Keys)) {
                $Base[$key][$inner] = $Override[$key][$inner]
            }
        }
        else {
            $Base[$key] = $Override[$key]
        }
    }
    return $Base
}

function Get-OrganizerConfig {
    <#
    .SYNOPSIS Loads the default settings and applies the user settings on top.
    .PARAMETER UserPath  User settings file. Missing file = defaults only.
    #>
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [string]$DefaultPath = (Join-Path $script:ModuleRoot 'config.default.psd1'),
        [string]$UserPath
    )
    $config = Import-PowerShellDataFile -Path $DefaultPath
    if ($UserPath -and (Test-Path -LiteralPath $UserPath)) {
        $user = Import-PowerShellDataFile -Path $UserPath
        if ($user -and $user.Count -gt 0) {
            $config = Merge-Hashtable -Base $config -Override $user
        }
    }
    return $config
}

function Resolve-OrganizerLanguage {
    <#
    .SYNOPSIS Maps a language setting to a supported language: en, pt-BR, es or zh-CN.
    .PARAMETER Language  'auto' (Windows display language) or a culture name such as 'pt-BR', 'es-MX', 'zh-TW'.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param([string]$Language = 'auto')

    if (-not $Language -or $Language -eq 'auto') {
        $Language = (Get-UICulture).Name
    }
    switch -Wildcard ($Language.ToLowerInvariant()) {
        'pt*'   { return 'pt-BR' }
        'es*'   { return 'es' }
        'zh*'   { return 'zh-CN' }
        default { return 'en' }
    }
}

function Get-OrganizerLocalization {
    <#
    .SYNOPSIS Loads folder names and messages for a language. Missing keys fall back to English.
    #>
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([string]$Language = 'en')

    $langDir = Join-Path $script:ModuleRoot 'lang'
    $text = Import-PowerShellDataFile -Path (Join-Path $langDir 'en.psd1')
    $path = Join-Path $langDir "$Language.psd1"
    if ($Language -ne 'en' -and (Test-Path -LiteralPath $path)) {
        $local = Import-PowerShellDataFile -Path $path
        $text = Merge-Hashtable -Base $text -Override $local
    }
    return $text
}

function Get-DownloadsFolder {
    <# .SYNOPSIS Real location of the Windows Downloads folder, including redirected folders. #>
    [CmdletBinding()]
    [OutputType([string])]
    param()

    $key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders'
    try {
        $value = (Get-ItemProperty -Path $key -ErrorAction Stop).'{374DE290-123F-4565-9164-39C4925E467B}'
        if ($value) {
            $value = [Environment]::ExpandEnvironmentVariables($value).TrimEnd('\')
            if (Test-Path -LiteralPath $value) { return $value }
        }
    }
    catch {
        Write-Verbose "Downloads folder not found in the registry: $_"
    }
    return (Join-Path $env:USERPROFILE 'Downloads')
}

#endregion

#region Classification (no file system access, fully testable)

function Get-FileExtension {
    <# .SYNOPSIS Lowercase extension. ".tar.gz" counts as one. "Report v1.2" has no extension. #>
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)][AllowEmptyString()][string]$Name)

    if ($Name -match '\.tar\.gz$') { return '.tar.gz' }
    $extension = [IO.Path]::GetExtension($Name)
    if ($extension -match '^\.\d+$') { return '' }
    return $extension.ToLowerInvariant()
}

function ConvertTo-SafeFolderName {
    <# .SYNOPSIS Removes characters Windows does not allow in folder names. #>
    [CmdletBinding()]
    [OutputType([string])]
    param([AllowEmptyString()][string]$Text)

    foreach ($char in [IO.Path]::GetInvalidFileNameChars()) {
        $Text = $Text.Replace([string]$char, '')
    }
    return $Text.Trim(' ._-')
}

function Get-EquipmentFolderName {
    <# .SYNOPSIS Folder name for an equipment or product code, using EquipmentAliases. #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)][string]$Code,
        [Parameter(Mandatory)][hashtable]$Config
    )
    if ($Config.EquipmentAliases) {
        foreach ($key in @($Config.EquipmentAliases.Keys)) {
            if ($key -ieq $Code) { return $Config.EquipmentAliases[$key] }
        }
    }
    return (ConvertTo-SafeFolderName $Code)
}

function Test-ProductImage {
    <#
    .SYNOPSIS True when an image looks like a product photo.
    .PARAMETER BaseName   File name without extension.
    .PARAMETER SourceUrl  Download address (HostUrl/ReferrerUrl), when known.
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)][AllowEmptyString()][string]$BaseName,
        [Parameter(Mandatory)][hashtable]$Config,
        [string]$SourceUrl = ''
    )

    $keywords = @($Config.ProductKeywords | Where-Object { $_ } | ForEach-Object {
            # A space in a keyword also matches "_", "-", "." or nothing: "Model Z" = "Model_Z" = "ModelZ"
            [regex]::Escape($_) -replace '\\ ', '[\s._\-]?'
        })
    if ($keywords.Count -gt 0) {
        $pattern = '(?<![A-Za-z])(' + ($keywords -join '|') + ')(?![A-Za-z])'
        if ($BaseName -match $pattern) { return $true }
    }

    if ($Config.ProductPartNumberPattern -and $BaseName -match $Config.ProductPartNumberPattern) {
        return $true
    }

    if ($SourceUrl) {
        foreach ($site in @($Config.ProductSites)) {
            if ($site -and $SourceUrl -match [regex]::Escape($site)) { return $true }
        }
    }
    return $false
}

function Get-FileClassification {
    <#
    .SYNOPSIS Decides where a file belongs, based on its name only.
    .OUTPUTS
        $null when the file must be left alone, otherwise an object with:
          Category   firmware, executables, images, productPhotos, otherTypes or a FileTypes key
          Parts      sub folders inside the category, e.g. @('CTRL8', '3.17')
          BaseName   name without extension and without the browser " (1)" suffix
          Extension  lowercase extension
        Empty Parts on executables means "no version found"; on otherTypes it means "no extension".
    #>
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][hashtable]$Config,
        [string]$SourceUrl = ''
    )

    $extension = Get-FileExtension $Name
    if ($extension -and @($Config.IgnoreExtensions) -contains $extension) { return $null }

    $baseName = $Name.Substring(0, $Name.Length - $extension.Length) -replace $script:BrowserCopySuffix, ''
    $result = [pscustomobject]@{
        Category  = $null
        Parts     = @()
        BaseName  = $baseName
        Extension = $extension
    }

    # Firmware package: CTRL8_R_3.17.2.46614_2026-11-27.zip
    if (@($Config.FirmwareExtensions) -contains $extension -and $baseName -match $Config.FirmwarePattern) {
        $equipment = $Matches.equipment
        $version = '{0}.{1}' -f $Matches.major, $Matches.minor
        $result.Category = 'firmware'
        $result.Parts = @((Get-EquipmentFolderName $equipment $Config), $version)
        return $result
    }

    # Executable: same firmware naming, or "<product> <version>"
    if (@($Config.ExecutableExtensions) -contains $extension) {
        $result.Category = 'executables'
        $product = $null
        $version = $null
        if ($baseName -match $Config.FirmwarePattern) {
            $product = $Matches.equipment
            $version = '{0}.{1}' -f $Matches.major, $Matches.minor
        }
        elseif ($baseName -match $script:ExecutableVersionPattern) {
            $version = '{0}.{1}' -f $Matches.major, $Matches.minor
            $product = ConvertTo-SafeFolderName ($Matches.name -replace $script:ExecutableNoiseSuffix, '')
        }
        if ($product) {
            $result.Parts = @((Get-EquipmentFolderName $product $Config), $version)
        }
        return $result
    }

    # Image: product photo or regular image
    if (@($Config.ImageExtensions) -contains $extension) {
        if (Test-ProductImage -BaseName $baseName -Config $Config -SourceUrl $SourceUrl) {
            $result.Category = 'productPhotos'
        }
        else {
            $result.Category = 'images'
        }
        return $result
    }

    # Anything else: by file type
    if ($Config.FileTypes) {
        foreach ($type in @($Config.FileTypes.Keys | Sort-Object)) {
            if (@($Config.FileTypes[$type]) -contains $extension) {
                $result.Category = $type
                return $result
            }
        }
    }

    $result.Category = 'otherTypes'
    if ($extension) {
        $result.Parts = @(ConvertTo-SafeFolderName $extension.TrimStart('.').ToUpperInvariant())
    }
    return $result
}

function Get-CategoryFolderName {
    <# .SYNOPSIS Folder name for a category: FolderNames setting, then language, then the key itself. #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)][string]$Key,
        [Parameter(Mandatory)][hashtable]$Config,
        [Parameter(Mandatory)][hashtable]$Localization
    )
    if ($Config.FolderNames -and $Config.FolderNames[$Key]) { return $Config.FolderNames[$Key] }
    if ($Localization.Folders -and $Localization.Folders[$Key]) { return $Localization.Folders[$Key] }
    return (ConvertTo-SafeFolderName $Key)
}

function Resolve-ProductPhotosPath {
    <# .SYNOPSIS Absolute path of the product photos folder. #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)][hashtable]$Config,
        [Parameter(Mandatory)][hashtable]$Localization,
        [Parameter(Mandatory)][string]$DownloadsPath
    )
    if ($Config.ProductPhotosPath) {
        return [Environment]::ExpandEnvironmentVariables($Config.ProductPhotosPath).TrimEnd('\')
    }
    return (Join-Path $DownloadsPath (Get-CategoryFolderName 'productPhotos' $Config $Localization))
}

function Resolve-TargetDirectory {
    <# .SYNOPSIS Absolute folder where a classified file goes. #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)][pscustomobject]$Classification,
        [Parameter(Mandatory)][hashtable]$Config,
        [Parameter(Mandatory)][hashtable]$Localization,
        [Parameter(Mandatory)][string]$DownloadsPath,
        [Parameter(Mandatory)][string]$ProductPhotosPath
    )
    if ($Classification.Category -eq 'productPhotos') { return $ProductPhotosPath }

    $directory = Join-Path $DownloadsPath (Get-CategoryFolderName $Classification.Category $Config $Localization)
    $parts = @($Classification.Parts)
    if ($parts.Count -eq 0) {
        if ($Classification.Category -eq 'executables') {
            $parts = @(Get-CategoryFolderName 'unversioned' $Config $Localization)
        }
        elseif ($Classification.Category -eq 'otherTypes') {
            $parts = @(Get-CategoryFolderName 'noExtension' $Config $Localization)
        }
    }
    foreach ($part in $parts) {
        $directory = Join-Path $directory $part
    }
    return $directory
}

#endregion

#region File operations

function Write-OrganizerLog {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][hashtable]$State,
        [Parameter(Mandatory)][string]$Message
    )
    $line = '{0:yyyy-MM-dd HH:mm:ss}  {1}' -f (Get-Date), $Message
    Write-Host $line
    if ($State.Preview) { return }
    try {
        if ((Test-Path -LiteralPath $State.LogPath) -and (Get-Item -LiteralPath $State.LogPath).Length -gt 1MB) {
            Move-Item -LiteralPath $State.LogPath -Destination "$($State.LogPath).old" -Force
        }
        Add-Content -LiteralPath $State.LogPath -Value $line -Encoding UTF8
    }
    catch {
        Write-Verbose "Could not write the log: $_"
    }
}

function Get-DownloadSourceUrl {
    <# .SYNOPSIS Download address that Chrome and Edge store in the file (Zone.Identifier stream). #>
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)][string]$Path)
    try {
        $lines = Get-Content -LiteralPath $Path -Stream 'Zone.Identifier' -ErrorAction Stop
        return (@($lines | Where-Object { $_ -match '^(HostUrl|ReferrerUrl)=' }) -join ' ')
    }
    catch {
        return ''
    }
}

function Test-FileUnlocked {
    <# .SYNOPSIS False while another program (a browser still downloading) has the file open. #>
    [CmdletBinding()]
    [OutputType([bool])]
    param([Parameter(Mandatory)][string]$Path)
    try {
        $stream = [IO.File]::Open($Path, 'Open', 'ReadWrite', 'None')
        $stream.Close()
        return $true
    }
    catch {
        return $false
    }
}

function Test-SameContent {
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)][string]$First,
        [Parameter(Mandatory)][string]$Second
    )
    if ((Get-Item -LiteralPath $First).Length -ne (Get-Item -LiteralPath $Second).Length) { return $false }
    return (Get-FileHash -LiteralPath $First).Hash -eq (Get-FileHash -LiteralPath $Second).Hash
}

function Get-DisplayPath {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)][hashtable]$State,
        [Parameter(Mandatory)][string]$Path
    )
    $prefix = $State.Downloads + '\'
    if ($Path.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) {
        return $Path.Substring($prefix.Length)
    }
    return $Path
}

function Move-OrganizerFile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][hashtable]$State,
        [Parameter(Mandatory)][IO.FileInfo]$File,
        [Parameter(Mandatory)][pscustomobject]$Classification,
        [Parameter(Mandatory)][string]$TargetDirectory
    )
    $messages = $State.Localization.Messages
    $baseName = $Classification.BaseName
    $extension = $Classification.Extension
    $target = Join-Path $TargetDirectory ($baseName + $extension)

    if ($State.Preview) {
        Write-OrganizerLog $State ($messages.PreviewMove -f $File.Name, (Get-DisplayPath $State $target))
        return
    }

    [void][IO.Directory]::CreateDirectory($TargetDirectory)

    if (Test-Path -LiteralPath $target) {
        if ($State.Config.DuplicateAction -eq 'RecycleBin' -and (Test-SameContent $File.FullName $target)) {
            [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile(
                $File.FullName,
                [Microsoft.VisualBasic.FileIO.UIOption]::OnlyErrorDialogs,
                [Microsoft.VisualBasic.FileIO.RecycleOption]::SendToRecycleBin)
            Write-OrganizerLog $State ($messages.Duplicate -f (Get-DisplayPath $State $target), $File.Name)
            return
        }
        $number = 2
        do {
            $target = Join-Path $TargetDirectory ('{0} ({1}){2}' -f $baseName, $number, $extension)
            $number++
        } while (Test-Path -LiteralPath $target)
    }

    [IO.File]::Move($File.FullName, $target)
    Write-OrganizerLog $State ($messages.Moved -f $File.Name, (Get-DisplayPath $State $target))
}

function Invoke-OrganizerSweep {
    <# .SYNOPSIS Organizes every file currently in the root of the Downloads folder. #>
    [CmdletBinding()]
    param([Parameter(Mandatory)][hashtable]$State)

    $skipAttributes = [IO.FileAttributes]::Hidden -bor [IO.FileAttributes]::System
    $files = @(Get-ChildItem -LiteralPath $State.Downloads -File -ErrorAction SilentlyContinue)

    foreach ($file in $files) {
        try {
            if ([int]($file.Attributes -band $skipAttributes) -ne 0) { continue }  # desktop.ini and similar
            if ($file.Name.StartsWith('~$')) { continue }                           # Office lock files

            $sourceUrl = ''
            if (@($State.Config.ImageExtensions) -contains (Get-FileExtension $file.Name)) {
                $sourceUrl = Get-DownloadSourceUrl $file.FullName
            }

            $classification = Get-FileClassification -Name $file.Name -Config $State.Config -SourceUrl $sourceUrl
            if (-not $classification) { continue }
            if (-not $State.Preview -and -not (Test-FileUnlocked $file.FullName)) { continue }  # still downloading

            $target = Resolve-TargetDirectory -Classification $classification -Config $State.Config `
                -Localization $State.Localization -DownloadsPath $State.Downloads `
                -ProductPhotosPath $State.ProductPhotos
            Move-OrganizerFile -State $State -File $file -Classification $classification -TargetDirectory $target
        }
        catch {
            Write-OrganizerLog $State ($State.Localization.Messages.Error -f $file.Name, $_.Exception.Message)
        }
    }
}

#endregion

#region Service

function Start-DownloadsOrganizer {
    <#
    .SYNOPSIS Organizes the Downloads folder and keeps watching it.
    .PARAMETER Preview     Shows where each file would go and exits. Nothing is moved.
    .PARAMETER Once        Organizes once and exits.
    .PARAMETER Language    Overrides the Language setting.
    .PARAMETER ConfigPath  User settings file.
    #>
    [CmdletBinding()]
    param(
        [switch]$Preview,
        [switch]$Once,
        [string]$Language,
        [string]$ConfigPath = (Join-Path (Get-OrganizerDataPath) 'config.psd1')
    )

    $config = Get-OrganizerConfig -UserPath $ConfigPath
    if ($Language) { $config.Language = $Language }
    $localization = Get-OrganizerLocalization (Resolve-OrganizerLanguage $config.Language)

    $downloads = Get-DownloadsFolder
    if ($config.DownloadsPath) {
        $downloads = [Environment]::ExpandEnvironmentVariables($config.DownloadsPath).TrimEnd('\')
    }

    $dataPath = Get-OrganizerDataPath
    [void][IO.Directory]::CreateDirectory($dataPath)

    $state = @{
        Config        = $config
        Localization  = $localization
        Downloads     = $downloads
        ProductPhotos = Resolve-ProductPhotosPath -Config $config -Localization $localization -DownloadsPath $downloads
        LogPath       = Join-Path $dataPath 'log.txt'
        Preview       = [bool]$Preview
    }

    Add-Type -AssemblyName Microsoft.VisualBasic

    if ($Preview) {
        Write-Host $localization.Messages.PreviewHeader -ForegroundColor Cyan
        Write-Host ''
    }
    if ($Preview -or $Once) {
        Invoke-OrganizerSweep $state
        return
    }

    # One instance per user session
    $created = $false
    $mutex = [System.Threading.Mutex]::new($true, $script:MutexName, [ref]$created)
    if (-not $created) {
        $mutex.Dispose()
        return
    }

    $watcher = $null
    try {
        Write-OrganizerLog $state ($localization.Messages.Started -f $downloads)
        Invoke-OrganizerSweep $state

        $watcher = [IO.FileSystemWatcher]::new($downloads)
        $watcher.IncludeSubdirectories = $false
        $watcher.NotifyFilter = [IO.NotifyFilters]'FileName, LastWrite, Size'
        Register-ObjectEvent -InputObject $watcher -EventName Created -SourceIdentifier 'DownloadsOrganizer.Created' | Out-Null
        Register-ObjectEvent -InputObject $watcher -EventName Renamed -SourceIdentifier 'DownloadsOrganizer.Renamed' | Out-Null
        $watcher.EnableRaisingEvents = $true

        $interval = [int]$config.ScanIntervalSeconds
        if ($interval -lt 5) { $interval = 5 }

        while ($true) {
            $signal = Wait-Event -Timeout $interval
            if ($signal) {
                Start-Sleep -Seconds 2   # let the browser finish renaming the file
                Get-Event | Remove-Event
            }
            try {
                Invoke-OrganizerSweep $state
            }
            catch {
                Write-OrganizerLog $state ($localization.Messages.Error -f $downloads, $_.Exception.Message)
            }
        }
    }
    finally {
        Unregister-Event -SourceIdentifier 'DownloadsOrganizer.Created' -ErrorAction SilentlyContinue
        Unregister-Event -SourceIdentifier 'DownloadsOrganizer.Renamed' -ErrorAction SilentlyContinue
        if ($watcher) { $watcher.Dispose() }
        $mutex.ReleaseMutex()
        $mutex.Dispose()
    }
}

function Stop-DownloadsOrganizer {
    <# .SYNOPSIS Stops every running instance for the current user. #>
    [CmdletBinding()]
    param()
    $pattern = "*$script:EntryScriptName*"
    Get-CimInstance -ClassName Win32_Process -Filter "Name='powershell.exe' OR Name='pwsh.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -like $pattern -and $_.ProcessId -ne $PID } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
}

#endregion

Export-ModuleMember -Function @(
    'Get-OrganizerDataPath'
    'Get-OrganizerConfig'
    'Resolve-OrganizerLanguage'
    'Get-OrganizerLocalization'
    'Get-DownloadsFolder'
    'Get-FileExtension'
    'Test-ProductImage'
    'Get-FileClassification'
    'Get-CategoryFolderName'
    'Resolve-ProductPhotosPath'
    'Resolve-TargetDirectory'
    'Invoke-OrganizerSweep'
    'Start-DownloadsOrganizer'
    'Stop-DownloadsOrganizer'
)

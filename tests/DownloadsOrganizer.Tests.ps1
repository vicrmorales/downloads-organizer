#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }

BeforeAll {
    $repoRoot = Split-Path -Parent $PSScriptRoot
    Import-Module (Join-Path $repoRoot 'src/DownloadsOrganizer.psm1') -Force
    $config = Get-OrganizerConfig
    $langDir = Join-Path $repoRoot 'src/lang'

    # Defaults with product rules filled in, as a user would set them
    $productConfig = Get-OrganizerConfig
    $productConfig.ProductKeywords = @('Acme', 'X200', 'Model Z')
    $productConfig.ProductPartNumberPattern = '(?<!\d)\d{4}[\s._\-]?\d{3}[\s._\-]?\d{3}(?!\d)'
    $productConfig.ProductSites = @('acme.example')
    $productConfig.EquipmentAliases = @{ GW = 'Gateway' }
}

Describe 'Firmware packages' {
    It 'sorts <File> into Firmware/<Path>' -ForEach @(
        @{ File = 'CTRL8_R_3.17.2.46614_2026-11-27.zip';          Path = 'CTRL8/3.17' }
        @{ File = 'CTRL6_R_3.16.6.42887_2026-10-05 (2).zip';      Path = 'CTRL6/3.16' }
        @{ File = 'SENSOR_R_3.16.6.42887_2026-10-05 (1).zip';     Path = 'SENSOR/3.16' }
        @{ File = 'HMI_D_4.2.0.1500_2026-09-01.7z';               Path = 'HMI/4.2' }
        @{ File = 'Gateway_R_3.17.2.46614_2026-11-27.tgz';        Path = 'Gateway/3.17' }
        @{ File = 'Gateway_R_3.16.6.42887_2026-10-05 (1).tgz';    Path = 'Gateway/3.16' }
    ) {
        $result = Get-FileClassification -Name $File -Config $config
        $result.Category | Should -Be 'firmware'
        ($result.Parts -join '/') | Should -Be $Path
    }

    It 'removes the " (n)" suffix added by the browser' {
        $result = Get-FileClassification -Name 'CTRL6_R_3.16.6.42887_2026-10-05 (2).zip' -Config $config
        $result.BaseName | Should -Be 'CTRL6_R_3.16.6.42887_2026-10-05'
        $result.Extension | Should -Be '.zip'
    }

    It 'treats .tar.gz as a single extension' {
        $result = Get-FileClassification -Name 'CTRL8_R_3.17.2.46614.tar.gz' -Config $config
        $result.Extension | Should -Be '.tar.gz'
        $result.BaseName | Should -Be 'CTRL8_R_3.17.2.46614'
    }

    It 'applies EquipmentAliases to the folder name' {
        $result = Get-FileClassification -Name 'gw_R_2.4.1.100.zip' -Config $productConfig
        ($result.Parts -join '/') | Should -Be 'Gateway/2.4'
    }

    It 'sends a regular zip to Archives' {
        (Get-FileClassification -Name 'report_v1.2.zip' -Config $config).Category | Should -Be 'archives'
    }
}

Describe 'Executables' {
    It 'sorts <File> into Executables/<Path>' -ForEach @(
        @{ File = 'Studio2_Setup_3.17.1.exe';               Path = 'Studio2/3.17' }
        @{ File = 'DataHub8_Server_Installer_8.12.0.exe';   Path = 'DataHub8_Server/8.12' }
        @{ File = 'Git-2.43.0-64-bit.exe';                  Path = 'Git/2.43' }
        @{ File = 'VSCodeUserSetup-x64-1.85.1.exe';         Path = 'VSCodeUserSetup/1.85' }
        @{ File = 'CTRL8_R_3.17.2.46614.exe';               Path = 'CTRL8/3.17' }
    ) {
        $result = Get-FileClassification -Name $File -Config $config
        $result.Category | Should -Be 'executables'
        ($result.Parts -join '/') | Should -Be $Path
    }

    It 'leaves Parts empty when the name has no version' {
        $result = Get-FileClassification -Name 'ChromeSetup.exe' -Config $config
        $result.Category | Should -Be 'executables'
        @($result.Parts).Count | Should -Be 0
    }
}

Describe 'Images' {
    It 'has no product rules by default' {
        (Get-FileClassification -Name 'X200_front.jpg' -Config $config).Category | Should -Be 'images'
    }

    It '<File> is a product photo' -ForEach @(
        @{ File = 'X200_front.jpg' }
        @{ File = 'x200-A61-50-10.png' }
        @{ File = 'model_z side.webp' }
        @{ File = 'ModelZ.png' }
        @{ File = 'acme-logo.svg' }
        @{ File = 'photo_1234 567 890.jpg' }
        @{ File = '1234567890.png' }
    ) {
        (Get-FileClassification -Name $File -Config $productConfig).Category | Should -Be 'productPhotos'
    }

    It '<File> is a regular image' -ForEach @(
        @{ File = 'IMG_20261208_103455.jpg' }
        @{ File = 'Screenshot 2026-12-08 103455.png' }
        @{ File = 'WhatsApp Image 2026-12-08 at 10.34.55.jpeg' }
        @{ File = 'Acmeville_map.png' }
        @{ File = 'BX200.png' }
    ) {
        (Get-FileClassification -Name $File -Config $productConfig).Category | Should -Be 'images'
    }

    It 'uses the download address when the name says nothing' {
        $url = 'HostUrl=https://www.acme.example/media/image.png'
        (Get-FileClassification -Name 'image.png' -Config $productConfig -SourceUrl $url).Category | Should -Be 'productPhotos'
        (Get-FileClassification -Name 'image.png' -Config $productConfig).Category | Should -Be 'images'
    }
}

Describe 'Other file types' {
    It 'sorts <File> into <Category>' -ForEach @(
        @{ File = 'Proposal.pdf';         Category = 'documents' }
        @{ File = 'Budget 2027.xlsx';     Category = 'spreadsheets' }
        @{ File = 'data.csv';             Category = 'spreadsheets' }
        @{ File = 'Training.pptx';        Category = 'presentations' }
        @{ File = 'drivers.rar';          Category = 'archives' }
        @{ File = 'agent.msi';            Category = 'installers' }
        @{ File = 'demo.mp4';             Category = 'videos' }
        @{ File = 'Meeting.msg';          Category = 'emails' }
        @{ File = 'fixture.step';         Category = 'cad' }
        @{ File = 'page.html';            Category = 'code' }
    ) {
        (Get-FileClassification -Name $File -Config $config).Category | Should -Be $Category
    }

    It 'groups unknown types by extension' {
        $result = Get-FileClassification -Name 'backup.bak' -Config $config
        $result.Category | Should -Be 'otherTypes'
        ($result.Parts -join '/') | Should -Be 'BAK'
    }

    It 'handles files without extension' {
        foreach ($name in 'README', 'Report v1.2') {
            $result = Get-FileClassification -Name $name -Config $config
            $result.Category | Should -Be 'otherTypes'
            @($result.Parts).Count | Should -Be 0
        }
    }

    It 'ignores downloads in progress' -ForEach @(
        @{ File = 'Unconfirmed 123456.crdownload' }
        @{ File = 'setup.exe.part' }
    ) {
        $result = Get-FileClassification -Name $File -Config $config
        $null -eq $result | Should -BeTrue
    }
}

Describe 'Target folders' {
    BeforeAll {
        $downloads = Join-Path $TestDrive 'Downloads'
    }

    It 'builds localized paths' -ForEach @(
        @{ Language = 'en';    File = 'ChromeSetup.exe'; Expected = 'Executables/_Other' }
        @{ Language = 'pt-BR'; File = 'ChromeSetup.exe'; Expected = 'Executáveis/_Outros' }
        @{ Language = 'es';    File = 'Proposal.pdf';    Expected = 'Documentos' }
        @{ Language = 'zh-CN'; File = 'README';          Expected = '其他/无扩展名' }
        @{ Language = 'zh-CN'; File = 'CTRL8_R_3.17.2.46614.zip'; Expected = '固件/CTRL8/3.17' }
    ) {
        $text = Get-OrganizerLocalization $Language
        $photos = Resolve-ProductPhotosPath -Config $config -Localization $text -DownloadsPath $downloads
        $classification = Get-FileClassification -Name $File -Config $config
        $target = Resolve-TargetDirectory -Classification $classification -Config $config `
            -Localization $text -DownloadsPath $downloads -ProductPhotosPath $photos
        $expectedPath = $downloads
        foreach ($part in $Expected -split '/') { $expectedPath = Join-Path $expectedPath $part }
        $target | Should -Be $expectedPath
    }

    It 'honors FolderNames and ProductPhotosPath' {
        $custom = Get-OrganizerConfig
        $custom.FolderNames = @{ documents = 'Docs' }
        $custom.ProductPhotosPath = Join-Path $TestDrive 'Photo Bank'
        $text = Get-OrganizerLocalization 'en'
        $photos = Resolve-ProductPhotosPath -Config $custom -Localization $text -DownloadsPath $downloads
        $photos | Should -Be (Join-Path $TestDrive 'Photo Bank')

        $doc = Get-FileClassification -Name 'Proposal.pdf' -Config $custom
        Resolve-TargetDirectory -Classification $doc -Config $custom -Localization $text `
            -DownloadsPath $downloads -ProductPhotosPath $photos | Should -Be (Join-Path $downloads 'Docs')
    }
}

Describe 'Settings' {
    It 'merges user settings over the defaults' {
        $userFile = Join-Path $TestDrive 'config.psd1'
        Set-Content -LiteralPath $userFile -Encoding UTF8 -Value @'
@{
    Language  = 'es'
    FileTypes = @{ backups = @('.bak') }
}
'@
        $merged = Get-OrganizerConfig -UserPath $userFile
        $merged.Language | Should -Be 'es'
        $merged.FileTypes.backups | Should -Contain '.bak'
        $merged.FileTypes.documents | Should -Contain '.pdf'
        (Get-FileClassification -Name 'backup.bak' -Config $merged).Category | Should -Be 'backups'
    }
}

Describe 'Languages' {
    It 'maps <Culture> to <Expected>' -ForEach @(
        @{ Culture = 'pt-BR'; Expected = 'pt-BR' }
        @{ Culture = 'pt-PT'; Expected = 'pt-BR' }
        @{ Culture = 'es-MX'; Expected = 'es' }
        @{ Culture = 'zh-TW'; Expected = 'zh-CN' }
        @{ Culture = 'de-DE'; Expected = 'en' }
        @{ Culture = 'en-US'; Expected = 'en' }
    ) {
        Resolve-OrganizerLanguage $Culture | Should -Be $Expected
    }

    It '<Language> has every key of the English file' -ForEach @(
        @{ Language = 'pt-BR' }
        @{ Language = 'es' }
        @{ Language = 'zh-CN' }
    ) {
        $english = Import-PowerShellDataFile -Path (Join-Path $langDir 'en.psd1')
        $local = Import-PowerShellDataFile -Path (Join-Path $langDir "$Language.psd1")
        $local.AppName | Should -Not -BeNullOrEmpty
        foreach ($section in 'Folders', 'Messages') {
            foreach ($key in $english[$section].Keys) {
                $local[$section][$key] | Should -Not -BeNullOrEmpty -Because "$Language.$section.$key is missing"
            }
        }
    }

    It '<Language> keeps the {0} and {1} placeholders' -ForEach @(
        @{ Language = 'pt-BR' }
        @{ Language = 'es' }
        @{ Language = 'zh-CN' }
    ) {
        $english = Import-PowerShellDataFile -Path (Join-Path $langDir 'en.psd1')
        $local = Import-PowerShellDataFile -Path (Join-Path $langDir "$Language.psd1")
        foreach ($key in $english.Messages.Keys) {
            foreach ($placeholder in '{0}', '{1}') {
                if ($english.Messages[$key].Contains($placeholder)) {
                    $local.Messages[$key].Contains($placeholder) | Should -BeTrue -Because "$Language.Messages.$key needs $placeholder"
                }
            }
        }
    }
}

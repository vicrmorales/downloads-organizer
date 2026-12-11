<div align="center">

# Downloads Organizer

**Keeps your Windows Downloads folder organized, automatically.**

Firmware and installers sorted by equipment and version. Product photos sent to a photo bank.
Everything else sorted by file type. In English, Português, Español and 中文.

[![CI](https://github.com/vicrmorales/downloads-organizer/actions/workflows/ci.yml/badge.svg)](https://github.com/vicrmorales/downloads-organizer/actions/workflows/ci.yml)
![Windows](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D6?logo=windows&logoColor=white)
![PowerShell](https://img.shields.io/badge/PowerShell-5.1%20%7C%207-5391FE?logo=powershell&logoColor=white)
![Languages](https://img.shields.io/badge/languages-en%20%7C%20pt--BR%20%7C%20es%20%7C%20zh--CN-0092BC)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)

</div>

---

## Why

If you work with devices, you download the same kind of files every week: firmware packages,
installers, product pictures, datasheets. After a month the Downloads folder has dozens of files
like `CTRL8_R_3.16.6.42887_2026-10-05 (1).zip` and nobody remembers which version is where.

Downloads Organizer runs quietly in the background and files each download the moment it
finishes. No admin rights, no installation of extra software, nothing to remember.

## Features

- **Firmware by equipment and version.** `CTRL8_R_3.17.2.46614_2026-11-27.zip` goes to `Firmware\CTRL8\3.17`.
- **Installers by product and version.** `Studio2_Setup_3.17.1.exe` goes to `Executables\Studio2\3.17`.
- **Product photo bank.** Images are recognized by your model names, part numbers or the website they came from.
- **Everything else by type.** Documents, Spreadsheets, Presentations, Archives, Videos, CAD and 3D, and more.
- **Four languages.** Folder names and messages follow the Windows display language, or the one you choose.
- **Safe by design.** Waits for downloads to finish, never overwrites a file, sends exact duplicates to the Recycle Bin, and has a preview mode.
- **Zero dependencies.** Plain PowerShell, which every Windows 10 and 11 machine already has.

## Example

Before:

```text
Downloads
├── CTRL8_R_3.17.2.46614_2026-11-27.zip
├── CTRL8_R_3.16.6.42887_2026-10-05 (1).zip
├── SENSOR_R_3.17.2.46614_2026-11-27.zip
├── Gateway_R_3.17.2.46614_2026-11-27.tgz
├── Studio2_Setup_3.17.1.exe
├── ChromeSetup.exe
├── X200_front.png
├── Screenshot 2026-12-08 103455.png
├── Proposal.pdf
├── Budget 2027.xlsx
└── backup.bak
```

After (with `ProductKeywords = @('X200')`):

```text
Downloads
├── Firmware
│   ├── CTRL8
│   │   ├── 3.16
│   │   └── 3.17
│   ├── Gateway
│   │   └── 3.17
│   └── SENSOR
│       └── 3.17
├── Executables
│   ├── Studio2
│   │   └── 3.17
│   └── _Other              ChromeSetup.exe (no version in the name)
├── Product Photos          X200_front.png
├── Images                  Screenshot 2026-12-08 103455.png
├── Documents               Proposal.pdf
├── Spreadsheets            Budget 2027.xlsx
└── Other
    └── BAK                 backup.bak
```

With Windows in Portuguese the same files go to `Executáveis`, `Banco de Fotos`, `Imagens`, `Documentos`
and so on. See [Languages](#languages).

## Installation

**Requirements:** Windows 10 or 11. Nothing else.

1. Download the latest `downloads-organizer-vX.Y.Z.zip` from [Releases](../../releases) and extract it.
2. Double-click **`Preview.bat`** to see where each file in your Downloads folder would go. Nothing is moved.
3. Double-click **`Install.bat`**.

That's it. The organizer cleans up your Downloads folder right away, keeps watching it, and starts
again every time you sign in to Windows.

Running `Install.bat` again updates the program and keeps your settings.

<details>
<summary>Install from source</summary>

```powershell
git clone https://github.com/vicrmorales/downloads-organizer.git
cd downloads-organizer
.\Install.bat
```

</details>

<details>
<summary>What the installer does</summary>

| Item | Location |
| --- | --- |
| Program | `%LOCALAPPDATA%\DownloadsOrganizer\app` |
| Your settings | `%LOCALAPPDATA%\DownloadsOrganizer\config.psd1` |
| Log | `%LOCALAPPDATA%\DownloadsOrganizer\log.txt` |
| Autostart | `Downloads Organizer` shortcut in your Startup folder |

It runs as your user, in a hidden PowerShell window. No service, no scheduled task, no admin rights.

</details>

## How files are sorted

Rules are applied in this order. The first one that matches wins.

| # | Rule | Example | Goes to |
| --- | --- | --- | --- |
| 1 | Firmware package: `<EQUIPMENT>_<letter>_<major>.<minor>...` in a `.zip`, `.tgz`, `.tar.gz` or `.7z` | `CTRL6_R_3.16.6.42887_2026-10-05.zip` | `Firmware\CTRL6\3.16` |
| 2 | Executable with a version in the name | `Git-2.43.0-64-bit.exe` | `Executables\Git\2.43` |
| 3 | Executable without a version | `ChromeSetup.exe` | `Executables\_Other` |
| 4 | Product photo (when configured) | `X200_front.jpg`, `1234 567 890.png` | `Product Photos` |
| 5 | Any other image | `IMG_20261208_103455.jpg` | `Images` |
| 6 | Known file type | `Proposal.pdf` | `Documents` |
| 7 | Unknown file type | `backup.bak` | `Other\BAK` |
| 8 | No extension | `README` | `Other\No extension` |

Details worth knowing:

- Only files in the root of Downloads are moved. Folders you create there are left alone.
- The ` (1)` suffix that browsers add to repeated downloads is removed from the new name.
- Setup words are dropped from installer folder names: `DataHub8_Server_Installer_8.12.0.exe` goes to `DataHub8_Server\8.12`.
- Files still being downloaded (`.crdownload`, `.part`, locked files), hidden files and Office lock files (`~$...`) are skipped.

### Product photos

Product photo detection is off until you tell it what your products are. Set any of these three
rules in your settings and an image is treated as a product photo when **any** of them matches:

1. **Product keywords** found as whole words in the name. With `ProductKeywords = @('X200', 'Model Z')`,
   `X200_front.jpg` and `model_z side.png` match, while `BX200.png` does not.
2. A **part number pattern**, for example `'(?<!\d)\d{4}[\s._\-]?\d{3}[\s._\-]?\d{3}(?!\d)'` to catch
   `1234567890` and `1234 567 890`.
3. **Product websites**. Chrome and Edge save the download address inside the file (the
   `Zone.Identifier` stream), so with `ProductSites = @('acme.com')` even `image.png` is recognized
   when it came from that site.

```powershell
@{
    ProductKeywords          = @('Acme', 'X200', 'Model Z')
    ProductPartNumberPattern = '(?<!\d)\d{4}[\s._\-]?\d{3}[\s._\-]?\d{3}(?!\d)'
    ProductSites             = @('acme.com')
}
```

## Configuration

Open `%LOCALAPPDATA%\DownloadsOrganizer\config.psd1`, uncomment the lines you need and run
`Install.bat` again to apply. Anything you leave out keeps its default value.

```powershell
@{
    Language          = 'pt-BR'
    ProductPhotosPath = '%OneDrive%\Banco de Fotos'
    ProductKeywords   = @('Acme', 'X200')
    FolderNames       = @{ documents = 'Docs' }
    EquipmentAliases  = @{ GW = 'Gateway' }
    FileTypes         = @{ backups = @('.bak') }
}
```

| Setting | Default | Description |
| --- | --- | --- |
| `Language` | `auto` | `auto`, `en`, `pt-BR`, `es` or `zh-CN`. `auto` follows Windows. |
| `DownloadsPath` | Windows Downloads | Folder to watch. Redirected and OneDrive folders are detected. |
| `ProductPhotosPath` | `Downloads\Product Photos` | Photo bank location. Environment variables allowed. |
| `ScanIntervalSeconds` | `20` | Safety scan interval. New files are caught instantly anyway. |
| `DuplicateAction` | `RecycleBin` | `RecycleBin` sends exact duplicates to the Recycle Bin. `Keep` saves them as `name (2).ext`. |
| `FolderNames` | `@{}` | Rename any target folder. |
| `FirmwarePattern` | see file | Regex with `equipment`, `major` and `minor` groups. |
| `EquipmentAliases` | `@{}` | Folder name for an equipment or product code. |
| `ProductKeywords` | `@()` | Words that mark an image as a product photo. |
| `ProductPartNumberPattern` | `''` | Regex for part numbers in image names. |
| `ProductSites` | `@()` | Text searched in the download address of images. |
| `FileTypes` | see file | Extensions per category. Add your own categories. |
| `IgnoreExtensions` | see file | Temporary download extensions that are never touched. |

The complete list with comments is in [`src/config.default.psd1`](src/config.default.psd1).

## Languages

The language changes folder names and messages. Pick one with the `Language` setting, or let it follow Windows.

| Category | English | Português (Brasil) | Español | 中文 (简体) |
| --- | --- | --- | --- | --- |
| Firmware | Firmware | Firmware | Firmware | 固件 |
| Executables | Executables | Executáveis | Ejecutables | 可执行文件 |
| Product photos | Product Photos | Banco de Fotos | Banco de Fotos | 产品图库 |
| Images | Images | Imagens | Imágenes | 图片 |
| Documents | Documents | Documentos | Documentos | 文档 |
| Spreadsheets | Spreadsheets | Planilhas | Hojas de cálculo | 电子表格 |
| Presentations | Presentations | Apresentações | Presentaciones | 演示文稿 |
| Archives | Archives | Compactados | Comprimidos | 压缩文件 |
| Other | Other | Outros | Otros | 其他 |

Changing the language later creates new folders with the new names. Existing folders are not renamed.

Want another language? Copy `src/lang/en.psd1`, translate it and open a pull request.
See [CONTRIBUTING.md](CONTRIBUTING.md).

## Usage

| Action | How |
| --- | --- |
| See what would happen | `Preview.bat` |
| Install or update | `Install.bat` |
| Stop and remove from startup | `Uninstall.bat` |
| Also delete program, settings and log | `Uninstall.bat -RemoveData` |
| Organize once, without installing | `powershell -ExecutionPolicy Bypass -File src\Start-DownloadsOrganizer.ps1 -Once` |
| Try another language | `Preview.bat -Language zh-CN` |
| Follow what it is doing | open `%LOCALAPPDATA%\DownloadsOrganizer\log.txt` |

Your organized folders are never deleted by the uninstaller.

## How it works

```text
 Sign in to Windows
        │
        ▼
 Startup shortcut ──► hidden PowerShell ──► Start-DownloadsOrganizer.ps1
                                                    │
                     ┌──────────────────────────────┤
                     ▼                              ▼
          FileSystemWatcher event          safety scan every 20 s
                     └──────────────┬───────────────┘
                                    ▼
                    for each file in the Downloads root:
                    skip if hidden, temporary or still locked
                    classify by name (and download address for images)
                    move to the target folder, never overwriting
                    write one line to log.txt
```

The classification is a pure function of the file name, so it is fully covered by unit tests.
The file watcher gives instant reaction; the periodic scan catches anything the watcher misses
(network drives, sleep and resume, bursts of files).

## Troubleshooting

<details>
<summary>Nothing happens when I double-click <code>Install.bat</code></summary>

Some companies block PowerShell scripts with a Group Policy. Open PowerShell and run:

```powershell
Get-ExecutionPolicy -List
```

If `MachinePolicy` or `UserPolicy` is `AllSigned` or `Restricted`, the scripts cannot run on that
computer without approval from your IT team.

</details>

<details>
<summary>Windows SmartScreen warns about the .bat files</summary>

Files downloaded from the internet are marked by Windows. Right-click the zip, choose
**Properties**, tick **Unblock**, then extract it again.

</details>

<details>
<summary>A file was not moved</summary>

Check `%LOCALAPPDATA%\DownloadsOrganizer\log.txt`. Files open in another program are retried
on the next scan. Run `Preview.bat` to see how a file would be classified.

</details>

<details>
<summary>Chinese characters show as question marks in the console</summary>

The console font has no Chinese glyphs. Folder names and the log file are correct. Use Windows
Terminal or pick a font such as *SimSun* in the console properties.

</details>

## Development

```powershell
# Unit tests (Pester 5)
Install-Module Pester -MinimumVersion 5.5.0 -Scope CurrentUser -Force -SkipPublisherCheck
Invoke-Pester ./tests -Output Detailed

# Lint
Install-Module PSScriptAnalyzer -Scope CurrentUser -Force
Invoke-ScriptAnalyzer -Path . -Recurse -Settings ./PSScriptAnalyzerSettings.psd1
```

```text
.
├── src
│   ├── DownloadsOrganizer.psm1        core module: classification, moving, watching
│   ├── Start-DownloadsOrganizer.ps1   entry point
│   ├── config.default.psd1            default settings
│   ├── config.template.psd1           user settings template
│   └── lang                           en, pt-BR, es, zh-CN
├── tests                              Pester tests
├── install.ps1 / Install.bat
├── uninstall.ps1 / Uninstall.bat
└── Preview.bat
```

CI runs the linter and the tests on Windows PowerShell 5.1 and PowerShell 7 for every push.
Pushing a tag like `v1.0.0` builds the zip and publishes a GitHub release.

## Contributing

Issues and pull requests are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md) first.

## License

[MIT](LICENSE) © 2026 Victor Cruz Morales

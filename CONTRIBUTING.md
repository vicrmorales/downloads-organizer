# Contributing

Thanks for helping. Bug reports, new file rules and new languages are all welcome.

## Reporting a problem

Open an issue with:

- the file name that was sorted wrong (or a similar one, if the real name is private)
- where it went and where you expected it
- your Windows version and display language
- the matching lines from `%LOCALAPPDATA%\DownloadsOrganizer\log.txt`

## Making a change

1. Fork the repository and create a branch from `main`.
2. Make your change. Keep it compatible with **Windows PowerShell 5.1**: no `??`, no ternary operator, no `-Parallel`.
3. Add or update tests in `tests/`. Classification rules must have a test case.
4. Run the checks:

   ```powershell
   Invoke-Pester ./tests -Output Detailed
   Invoke-ScriptAnalyzer -Path . -Recurse -Settings ./PSScriptAnalyzerSettings.psd1
   ```

5. Add a line under `Unreleased` in `CHANGELOG.md`.
6. Open a pull request.

## Code style

- Code, comments and commit messages in English.
- Approved PowerShell verbs only (`Get-Verb`).
- Four spaces, no tabs. `.ps1`, `.psm1` and `.psd1` files are saved as **UTF-8 with BOM** and CRLF
  line endings, so Windows PowerShell 5.1 reads accented and Chinese characters correctly.
  `.editorconfig` and `.gitattributes` take care of this in most editors.
- Text the user sees goes in `src/lang/*.psd1`, never hard-coded.

## Adding a language

1. Copy `src/lang/en.psd1` to `src/lang/<culture>.psd1`, for example `fr.psd1`.
2. Translate every value. Keep the keys and the `{0}` / `{1}` placeholders as they are.
3. Add the culture to `Resolve-OrganizerLanguage` in `src/DownloadsOrganizer.psm1`.
4. Add it to `ValidateSet` in `src/Start-DownloadsOrganizer.ps1` and to the language lists in
   `config.default.psd1`, `config.template.psd1` and `README.md`.
5. Add it to the `Languages` tests. The tests check that no key or placeholder is missing.

## Releasing

Maintainers update `CHANGELOG.md`, then push a tag:

```bash
git tag v1.1.0
git push origin v1.1.0
```

The release workflow builds the zip and publishes the GitHub release.

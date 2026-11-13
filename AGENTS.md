# ADEssentials

PowerShell module for Active Directory administration: ACLs and ownership,
forest and domain health, replication, sites, trusts, DNS, DHCP, group
membership, LAPS/BitLocker and HTML reports built with PSWriteHTML.

## Layout

- `Public/`: exported functions, one function per file.
- `Private/`: internal helpers, one function per file. `Configuration.*.ps1`
  files hold report and property definitions.
- `Tests/`: Pester tests. `ADEssentials.Tests.ps1` at the root imports the
  module and runs them.
- `Build/Build-Module.ps1`: build, merge and publishing through PSPublishModule.
- `Examples/`: runnable usage examples, mostly against a live domain.
- `Docs/`: older generated command help (see Generated files).
- `Website/content/`: curated pages the Evotec website imports. Follow
  `Website/README.md`; don't mirror `Examples/` into it.

## Build and test

```powershell
./ADEssentials.Tests.ps1                     # run the Pester suite
./Build/Build-Module.ps1                     # build into Artefacts/ (Unpacked and Packed)
```

`-RunMode` accepts `Manifest`, `Build` (default) and `Publish`. `Publish` signs
the module and pushes to the PowerShell Gallery and GitHub. Only run it for a
release.

## Generated files

- The build rewrites `ADEssentials.psd1` (version, `FunctionsToExport`,
  required modules). Change `Build/Build-Module.ps1`, not the manifest.
- Documentation generation is disabled in the build, so `Docs/*.md` is older
  generated output and doesn't cover every command. Don't hand-edit it; keep
  help in the function's comment-based help.
- `Artefacts/` is build output and is ignored.

## Conventions

- Support Windows PowerShell 5.1 and PowerShell 7. Don't use PowerShell 7-only
  syntax.
- K&R/OTBS braces, 4-space indentation, full parameter names. The build
  formatter applies the same rules when merging.
- Comment-based help goes inside the function, after the `function` line and
  before `[CmdletBinding()]`, with `.SYNOPSIS`, `.DESCRIPTION`, `.PARAMETER`
  and `.EXAMPLE`.
- Source files are UTF-8 with BOM. Keep the BOM when editing or adding files.
- Commands that need RSAT modules (`ActiveDirectory`, `DnsServer`,
  `DhcpServer`) must still let the module import without them; fail at the
  call site instead.
- Commit and PR titles use Conventional Commits with Gitmoji:
  `fix(build): 🐛 Keep merged helpers as approved donors`.

## Gotchas

- Most commands query a live forest. Unit tests dot-source the function and
  stub the directory calls; follow that pattern for new tests.
- `Tests/Get-WinADObjects.Tests.ps1` runs against a real lab domain and fails
  anywhere else. Don't treat its failure as a regression.
- Don't run `Set-*`, `Remove-*`, `Repair-*` or `Sync-*` commands against a
  domain unless the task asks for it.

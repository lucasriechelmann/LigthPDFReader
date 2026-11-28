<#
  Builds the Microsoft Store package: dist/LightPdf-<version>-x64.msix.

  Same Native AOT build as Package.ps1 (installer + zip), plus the MSIX manifest (store/AppxManifest.xml,
  identity from store/StoreIdentity.psd1), the Store logos (store/Assets, from Make-Icons.ps1 -StoreAssets)
  and resources.pri. Needs the Windows 10/11 SDK (makeappx, makepri).

  The .msix is unsigned on purpose: upload it to Partner Center, which signs it. (Double-clicking it
  therefore fails with 0x800B010A; that's expected.)

  -Install    also install the staged package on this PC for testing (Add-AppxPackage -Register; needs
              Developer Mode, no certificate). Remove it before installing from the Store (same identity):
                Get-AppxPackage <IdentityName> | Remove-AppxPackage
  -SkipTests  don't run the unit tests first.
#>
param(
    [switch]$Install,
    [switch]$SkipTests
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot

# --- version + identity --------------------------------------------------------------------------------
$version = ([xml](Get-Content (Join-Path $root 'Directory.Build.props'))).Project.PropertyGroup.Version | Where-Object { $_ } | Select-Object -First 1
if (-not $version) { throw 'No <Version> in Directory.Build.props' }
$parts = @($version.Split('.'))
while ($parts.Count -lt 4) { $parts += '0' }
# The Store reserves the 4th (revision) part: it must be 0.
if ($parts.Count -gt 4 -or $parts[3] -ne '0') { throw "Version '$version' must be major.minor.build (MSIX revision must be 0)." }
$msixVersion = $parts -join '.'

$identity = Import-PowerShellDataFile (Join-Path $root 'store/StoreIdentity.psd1')
foreach ($key in 'IdentityName', 'Publisher', 'PublisherDisplayName', 'DisplayName') {
    if (-not $identity[$key]) { throw "store/StoreIdentity.psd1 is missing $key." }
}

# Package family name = Name + '_' + 13 chars of Crockford base32 over the first 8 bytes (+1 zero bit) of
# SHA-256(UTF-16LE Publisher). Recomputing it catches a mistyped Publisher before Partner Center does.
function Get-PublisherId([string]$publisher) {
    $hash = [Security.Cryptography.SHA256]::HashData([Text.Encoding]::Unicode.GetBytes($publisher))
    $bits = -join ($hash[0..7] | ForEach-Object { [Convert]::ToString($_, 2).PadLeft(8, '0') }) + '0'
    $alphabet = '0123456789abcdefghjkmnpqrstvwxyz'
    -join (0..12 | ForEach-Object { $alphabet[[Convert]::ToInt32($bits.Substring($_ * 5, 5), 2)] })
}
$familyName = "$($identity.IdentityName)_$(Get-PublisherId $identity.Publisher)"
if ($identity.PackageFamilyName) {
    if ($identity.PackageFamilyName -ne $familyName) {
        throw "Package family name mismatch: Partner Center says $($identity.PackageFamilyName), Name + Publisher give $familyName. Check store/StoreIdentity.psd1."
    }
} else {
    Write-Warning 'store/StoreIdentity.psd1 has no PackageFamilyName yet (local test identity): fill in the Partner Center values before uploading.'
}

# --- Windows SDK tools ---------------------------------------------------------------------------------
$sdkBin = Get-ChildItem (Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\bin') -Directory -Filter '10.*' -ErrorAction SilentlyContinue |
    Where-Object { Test-Path (Join-Path $_.FullName 'x64\makeappx.exe') } |
    Sort-Object { [version]$_.Name } -Descending | Select-Object -First 1
if (-not $sdkBin) { throw 'Windows SDK not found (needs makeappx.exe): install the Windows 10/11 SDK.' }
$makeappx = Join-Path $sdkBin.FullName 'x64\makeappx.exe'
$makepri  = Join-Path $sdkBin.FullName 'x64\makepri.exe'

function Invoke-Tool([string]$exe, [string[]]$arguments) {
    $output = & $exe @arguments 2>&1
    if ($LASTEXITCODE -ne 0) {
        $output | Write-Host
        throw "$(Split-Path $exe -Leaf) failed ($LASTEXITCODE)"
    }
}

# --- build ---------------------------------------------------------------------------------------------
if (-not $SkipTests) {
    dotnet test (Join-Path $root 'LightPDFReader.slnx') -c Release
    if ($LASTEXITCODE -ne 0) { throw "Tests failed ($LASTEXITCODE)" }
}

& (Join-Path $PSScriptRoot 'Publish.ps1')
$publish = Join-Path $root 'publish'
& (Join-Path $PSScriptRoot 'Write-Notices.ps1') -Destination $publish -Version $version

# --- stage: app files + logos + manifest ---------------------------------------------------------------
$dist  = Join-Path $root 'dist'
$stage = Join-Path $dist 'msix-stage'
$work  = Join-Path $dist 'msix-work'      # outside the stage, so it doesn't end up in the package
Remove-Item -Recurse -Force $stage, $work -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $stage, $work | Out-Null

Copy-Item (Join-Path $publish '*') $stage -Recurse
$assets = Join-Path $root 'store/Assets'
if (-not (Test-Path (Join-Path $assets 'StoreLogo.scale-100.png'))) { throw 'store/Assets is empty: run tools/Make-Icons.ps1 -StoreAssets.' }
Copy-Item $assets (Join-Path $stage 'Assets') -Recurse

$values = @{
    IdentityName         = $identity.IdentityName
    Publisher            = $identity.Publisher
    PublisherDisplayName = $identity.PublisherDisplayName
    DisplayName          = $identity.DisplayName
    Version              = $msixVersion
}
$manifest = Get-Content (Join-Path $root 'store/AppxManifest.xml') -Raw
foreach ($k in $values.Keys) { $manifest = $manifest.Replace("{{$k}}", [Security.SecurityElement]::Escape($values[$k])) }
if ($manifest -match '\{\{\w+\}\}') { throw "Unfilled manifest placeholder: $($Matches[0])" }
$manifestPath = Join-Path $stage 'AppxManifest.xml'
[IO.File]::WriteAllText($manifestPath, $manifest)

# --- resources.pri: lets Windows pick the scale-*/targetsize-* logo for each place it shows one -----------
$priConfig = Join-Path $work 'priconfig.xml'
Invoke-Tool $makepri @('createconfig', '/cf', $priConfig, '/dq', 'en-US', '/pv', '10.0.0', '/o')
# The default config splits scales/languages into resource-pack PRIs, which only a bundle uses; this is a
# single package, so keep every logo in one resources.pri.
[xml]$cfg = Get-Content $priConfig
$cfg.resources.RemoveChild($cfg.resources.packaging) | Out-Null
$cfg.Save($priConfig)
Invoke-Tool $makepri @('new', '/pr', $stage, '/cf', $priConfig, '/mn', $manifestPath, '/of', (Join-Path $stage 'resources.pri'), '/o')

# --- pack ----------------------------------------------------------------------------------------------
$msix = Join-Path $dist "LightPdf-$version-x64.msix"
Invoke-Tool $makeappx @('pack', '/d', $stage, '/p', $msix, '/o')

# --- optional local install ----------------------------------------------------------------------------
if ($Install) {
    # Registering the staged folder installs without a signature (Developer Mode), so there's no test
    # certificate to trust machine-wide.
    Get-AppxPackage -Name $identity.IdentityName | Remove-AppxPackage
    Add-AppxPackage -Register $manifestPath
    Write-Host "Installed $familyName. Start it with:  Start-Process 'shell:AppsFolder\$familyName!App'"
    Write-Host "Remove it with:  Get-AppxPackage $($identity.IdentityName) | Remove-AppxPackage"
}

Remove-Item -Recurse -Force $work -ErrorAction SilentlyContinue
Get-Item $msix | Format-Table Name, @{ n = 'MB'; e = { [math]::Round($_.Length / 1MB, 1) } }
Write-Host "MSIX $msixVersion ($($identity.IdentityName)) -> $msix"

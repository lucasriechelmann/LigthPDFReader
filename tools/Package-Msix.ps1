<#
  Builds the Microsoft Store package: dist/LightPdf-<version>-x64.msix.

  Same Native AOT build as Package.ps1 (installer + zip), plus the MSIX manifest (store/AppxManifest.xml,
  identity from store/StoreIdentity.psd1), the Store logos (store/Assets, from Make-Icons.ps1 -StoreAssets)
  and resources.pri. Needs the Windows 10/11 SDK (makeappx, makepri, signtool).

  Upload the unsigned .msix to Partner Center; the Store signs it.

  -LocalTestSign  also sign it with a self-signed certificate (subject = Publisher), for installing on this
                  PC before submitting. Windows only installs it once that certificate is trusted (see output).
  -SkipTests      don't run the unit tests first.
#>
param(
    [switch]$LocalTestSign,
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
if ($identity.Publisher -eq 'CN=LightPdf Local Test' -and -not $LocalTestSign) {
    Write-Warning 'store/StoreIdentity.psd1 still has the local test identity: fill in the Partner Center values before uploading.'
}

# --- Windows SDK tools ---------------------------------------------------------------------------------
$sdkBin = Get-ChildItem (Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\bin') -Directory -Filter '10.*' -ErrorAction SilentlyContinue |
    Where-Object { Test-Path (Join-Path $_.FullName 'x64\makeappx.exe') } |
    Sort-Object { [version]$_.Name } -Descending | Select-Object -First 1
if (-not $sdkBin) { throw 'Windows SDK not found (needs makeappx.exe): install the Windows 10/11 SDK.' }
$makeappx = Join-Path $sdkBin.FullName 'x64\makeappx.exe'
$makepri  = Join-Path $sdkBin.FullName 'x64\makepri.exe'
$signtool = Join-Path $sdkBin.FullName 'x64\signtool.exe'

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

# --- optional local test signature ---------------------------------------------------------------------
if ($LocalTestSign) {
    $subject = $identity.Publisher
    $cert = Get-ChildItem Cert:\CurrentUser\My |
        Where-Object { $_.Subject -eq $subject -and $_.NotAfter -gt (Get-Date).AddDays(1) -and $_.HasPrivateKey } |
        Sort-Object NotAfter -Descending | Select-Object -First 1
    if (-not $cert) {
        $cert = New-SelfSignedCertificate -Type Custom -Subject $subject -KeyUsage DigitalSignature `
            -FriendlyName 'LightPdf MSIX local test' -CertStoreLocation Cert:\CurrentUser\My `
            -TextExtension @('2.5.29.37={text}1.3.6.1.5.5.7.3.3', '2.5.29.19={text}')
        Write-Host "Created test certificate $($cert.Thumbprint) ($subject) in Cert:\CurrentUser\My"
    }
    $cer = Join-Path $dist 'LightPdf-LocalTest.cer'
    Export-Certificate -Cert $cert -FilePath $cer | Out-Null
    Invoke-Tool $signtool @('sign', '/fd', 'SHA256', '/sha1', $cert.Thumbprint, $msix)

    Write-Host ''
    Write-Host 'Signed for local testing only. To install it, trust the certificate once (admin PowerShell):'
    Write-Host "  Import-Certificate -FilePath '$cer' -CertStoreLocation Cert:\LocalMachine\TrustedPeople"
    Write-Host "then:  Add-AppxPackage '$msix'"
}

Remove-Item -Recurse -Force $work -ErrorAction SilentlyContinue
Get-Item $msix | Format-Table Name, @{ n = 'MB'; e = { [math]::Round($_.Length / 1MB, 1) } }
Write-Host "MSIX $msixVersion ($($identity.IdentityName)) -> $msix"

<#
  Builds the release: Native AOT publish, LICENSE + THIRD-PARTY-NOTICES.txt next to the exe,
  a portable zip, and (if Inno Setup 6 is installed) a per-user installer. Output goes to ./dist.
#>
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot

$version = ([xml](Get-Content (Join-Path $root 'Directory.Build.props'))).Project.PropertyGroup.Version | Where-Object { $_ } | Select-Object -First 1
if (-not $version) { throw 'No <Version> in Directory.Build.props' }

& (Join-Path $PSScriptRoot 'Publish.ps1')
$publish = Join-Path $root 'publish'

& (Join-Path $PSScriptRoot 'Write-Notices.ps1') -Destination $publish -Version $version

# --- portable zip --------------------------------------------------------------------------------------
$dist = Join-Path $root 'dist'
New-Item -ItemType Directory -Force $dist | Out-Null
$zip = Join-Path $dist "LightPdf-$version-win-x64-portable.zip"
Remove-Item $zip -ErrorAction SilentlyContinue
Compress-Archive -Path (Join-Path $publish '*') -DestinationPath $zip -CompressionLevel Optimal

# --- installer -----------------------------------------------------------------------------------------
$iscc = @(
    (Join-Path $env:LOCALAPPDATA 'Programs\Inno Setup 6\ISCC.exe'),
    (Join-Path ${env:ProgramFiles(x86)} 'Inno Setup 6\ISCC.exe'),
    (Join-Path $env:ProgramFiles 'Inno Setup 6\ISCC.exe')
) | Where-Object { Test-Path $_ } | Select-Object -First 1
if ($iscc) {
    & $iscc /Q "/DAppVersion=$version" (Join-Path $root 'installer\LightPdf.iss')
    if ($LASTEXITCODE -ne 0) { throw "Inno Setup failed ($LASTEXITCODE)" }
} else {
    Write-Warning 'Inno Setup 6 not found: skipped the installer (portable zip only).'
}

Get-ChildItem $dist -File | Format-Table Name, @{ n = 'MB'; e = { [math]::Round($_.Length / 1MB, 1) } }

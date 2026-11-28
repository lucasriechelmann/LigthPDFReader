<#
  Writes LICENSE.txt and THIRD-PARTY-NOTICES.txt into a release folder (next to LightPdf.exe).
  Shared by Package.ps1 (installer + zip) and Package-Msix.ps1 (Microsoft Store).
#>
param(
    [Parameter(Mandatory)] [string]$Destination,
    [Parameter(Mandatory)] [string]$Version
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot

Copy-Item (Join-Path $root 'LICENSE') (Join-Path $Destination 'LICENSE.txt') -Force

$pdfiumLicenses = Join-Path $root 'native/pdfium/win-x64/licenses'
$licenses = Join-Path $root 'licenses'
$sections = @(
    @{ Title = 'PDFium (pdfium.dll)';                          File = Join-Path $pdfiumLicenses 'pdfium.txt' }
    @{ Title = 'pdfium-binaries build scripts';                File = Join-Path $pdfiumLicenses 'pdfium-binaries-build-scripts.txt' }
    @{ Title = 'Avalonia UI';                                  File = Join-Path $licenses 'avalonia.txt' }
    @{ Title = 'SkiaSharp (libSkiaSharp.dll)';                 File = Join-Path $licenses 'skiasharp.txt' }
    @{ Title = 'HarfBuzzSharp (libHarfBuzzSharp.dll)';         File = Join-Path $licenses 'harfbuzzsharp.txt' }
    @{ Title = 'ANGLE (av_libglesv2.dll)';                     File = Join-Path $licenses 'angle.txt' }
    @{ Title = '.NET runtime (compiled into LightPdf.exe)';    File = Join-Path $licenses 'dotnet.txt' }
)
# Libraries bundled inside pdfium.dll (FreeType, libjpeg-turbo, zlib, ...).
foreach ($f in Get-ChildItem $pdfiumLicenses -File | Where-Object { $_.Name -notin 'pdfium.txt', 'pdfium-binaries-build-scripts.txt' } | Sort-Object Name) {
    $sections += @{ Title = "$($f.BaseName) (bundled in pdfium.dll)"; File = $f.FullName }
}
$sections += @{ Title = 'Third-party notices for SkiaSharp / HarfBuzzSharp native libraries'; File = Join-Path $licenses 'skiasharp-third-party-notices.txt' }
$sections += @{ Title = 'Third-party notices for the .NET runtime';                       File = Join-Path $licenses 'dotnet-third-party-notices.txt' }

$sb = [System.Text.StringBuilder]::new()
[void]$sb.AppendLine("LightPdf $Version includes the following third-party software.")
[void]$sb.AppendLine('LightPdf itself is licensed under the MIT License (LICENSE.txt).')
foreach ($s in $sections) {
    if (-not (Test-Path $s.File)) { throw "Missing license file: $($s.File)" }
    [void]$sb.AppendLine().AppendLine('=' * 78).AppendLine($s.Title).AppendLine('=' * 78).AppendLine()
    [void]$sb.AppendLine((Get-Content $s.File -Raw).TrimEnd())
}
[System.IO.File]::WriteAllText((Join-Path $Destination 'THIRD-PARTY-NOTICES.txt'), $sb.ToString())

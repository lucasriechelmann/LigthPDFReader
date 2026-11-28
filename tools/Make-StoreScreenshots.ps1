<#
  Takes the Microsoft Store screenshots (1920x1080 PNG) into store/screenshots.

  Runs the Debug build against a throwaway data folder (LIGHTPDF_DATA_DIR), so the real settings and
  recent files are never read or changed, and opens store/screenshots/demo/LightPdf-tour.pdf (made from
  tools/site/sample.html). Captures with PrintWindow, so other windows can't get in the shot.

  Close every LightPdf window first: a running LightPdf would receive the files (single instance).
#>
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$outDir = Join-Path $root 'store/screenshots'
$demo = Join-Path $outDir 'demo/LightPdf-tour.pdf'
if (-not (Test-Path $demo)) { throw "Missing $demo (print tools/site/sample.html to PDF with Edge, see its header)." }
if (Get-Process LightPdf -ErrorAction SilentlyContinue) { throw 'Close LightPdf first (it would receive the files).' }

dotnet build (Join-Path $root 'src/LightPdf.App') -c Debug | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Debug build failed' }
$exe = Join-Path $root 'src/LightPdf.App/bin/Debug/net10.0/win-x64/LightPdf.exe'

Add-Type -AssemblyName System.Drawing
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class Shot {
    [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr ctx);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int hgt, uint flags);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr dc, uint flags);
    [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr h, int attr, out RECT r, int size);
    [StructLayout(LayoutKind.Sequential)] struct RECT { public int L, T, R, B; }

    // Window rect, then the visible frame relative to it: [w, h, x, y, visW, visH] in physical pixels.
    public static int[] Bounds(IntPtr h) {
        SetThreadDpiAwarenessContext(new IntPtr(-4)); // per-monitor v2: physical pixels
        RECT win, vis; GetWindowRect(h, out win); DwmGetWindowAttribute(h, 9, out vis, 16); // extended frame bounds
        return new[] { win.R - win.L, win.B - win.T, vis.L - win.L, vis.T - win.T, vis.R - vis.L, vis.B - vis.T };
    }

    // Sizes the window so its visible frame (without Windows 11's invisible resize borders) is w x h.
    public static void Resize(IntPtr h, int w, int hgt) {
        SetThreadDpiAwarenessContext(new IntPtr(-4));
        SetWindowPos(h, IntPtr.Zero, 0, 0, w, hgt, 0x0014); // NOZORDER | NOACTIVATE
        int[] b = Bounds(h);
        SetWindowPos(h, IntPtr.Zero, 0, 0, w + b[0] - b[4], hgt + b[1] - b[5], 0x0014);
    }
}
'@

function Save-Window([IntPtr]$hwnd, [string]$path) {
    $b = [Shot]::Bounds($hwnd)
    $full = New-Object System.Drawing.Bitmap $b[0], $b[1]
    $g = [System.Drawing.Graphics]::FromImage($full)
    $dc = $g.GetHdc()
    [void][Shot]::PrintWindow($hwnd, $dc, 2) # PW_RENDERFULLCONTENT: includes GPU-drawn content
    $g.ReleaseHdc($dc); $g.Dispose()
    $visible = $full.Clone((New-Object System.Drawing.Rectangle $b[2], $b[3], $b[4], $b[5]), $full.PixelFormat)
    $visible.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
    $visible.Dispose(); $full.Dispose()
}

# Driven only through UI Automation (no keystrokes, which could land in another window).
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
function Invoke-Button([IntPtr]$hwnd, [string]$name) {
    $root = [Windows.Automation.AutomationElement]::FromHandle($hwnd)
    $cond = New-Object Windows.Automation.PropertyCondition([Windows.Automation.AutomationElement]::NameProperty, $name)
    $el = $root.FindFirst('Descendants', $cond)
    if (-not $el) { throw "No '$name' button" }
    $pattern = $null
    if ($el.TryGetCurrentPattern([Windows.Automation.TogglePattern]::Pattern, [ref]$pattern)) { $pattern.Toggle() }
    else { $el.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke() }
}
function Set-ScrollPercent([IntPtr]$hwnd, [double]$percent) {
    $root = [Windows.Automation.AutomationElement]::FromHandle($hwnd)
    $cond = New-Object Windows.Automation.PropertyCondition([Windows.Automation.AutomationElement]::IsScrollPatternAvailableProperty, $true)
    $scroller = $root.FindAll('Descendants', $cond) | Where-Object {
        $_.GetCurrentPattern([Windows.Automation.ScrollPattern]::Pattern).Current.VerticallyScrollable } | Select-Object -First 1
    if (-not $scroller) { throw 'No scrollable document view' }
    $scroller.GetCurrentPattern([Windows.Automation.ScrollPattern]::Pattern).SetScrollPercent(-1, $percent)
}

$shots = @(
    @{ Name = '1-light';  Theme = 'Light'; Invert = $false; Args = @();                 Steps = { param($h) Invoke-Button $h 'Fit page' } }
    @{ Name = '2-dark';   Theme = 'Dark';  Invert = $false; Args = @();                 Steps = { param($h) Set-ScrollPercent $h 22 } }
    @{ Name = '3-night';  Theme = 'Dark';  Invert = $true;  Args = @();                 Steps = { param($h) Set-ScrollPercent $h 38 } }
    @{ Name = '4-search'; Theme = 'Light'; Invert = $false; Args = @('--find', 'text'); Steps = { param($h) Set-ScrollPercent $h 22 } }
)

$data = Join-Path ([IO.Path]::GetTempPath()) ("lightpdf-shots-" + [Guid]::NewGuid().ToString('N'))
try {
    foreach ($s in $shots) {
        Remove-Item -Recurse -Force $data -ErrorAction SilentlyContinue
        New-Item -ItemType Directory -Force $data | Out-Null
        @{ Theme = $s.Theme; InvertPageColors = $s.Invert } | ConvertTo-Json | Set-Content (Join-Path $data 'settings.json')

        $env:LIGHTPDF_DATA_DIR = $data
        $p = Start-Process $exe -ArgumentList (@("`"$demo`"") + $s.Args) -PassThru
        $deadline = (Get-Date).AddSeconds(20)
        while ($p.MainWindowHandle -eq 0 -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 200; $p.Refresh() }
        if ($p.MainWindowHandle -eq 0) { throw "No window for $($s.Name)" }

        [Shot]::Resize($p.MainWindowHandle, 1920, 1080)
        Start-Sleep -Seconds 2
        & $s.Steps $p.MainWindowHandle
        Start-Sleep -Seconds 3 # pages render after the resize / scroll
        $file = Join-Path $outDir "$($s.Name).png"
        Save-Window $p.MainWindowHandle $file
        Write-Host "$($s.Name).png"

        $p.CloseMainWindow() | Out-Null
        if (-not $p.WaitForExit(5000)) { $p.Kill() }
    }
}
finally {
    Remove-Item Env:LIGHTPDF_DATA_DIR -ErrorAction SilentlyContinue
    Remove-Item -Recurse -Force $data -ErrorAction SilentlyContinue
}

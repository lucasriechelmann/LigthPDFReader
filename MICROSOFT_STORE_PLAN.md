# Microsoft Store Publishing Plan — LightPDFReader (LightPdf)

Goal: Publish **LightPdf** for free on the Microsoft Store as an **MSIX** package so Microsoft signs it for free (no SmartScreen warnings), handles automatic updates, and makes it discoverable to Windows users searching for a fast, zero-bloat PDF reader — while keeping existing GitHub Releases (Inno Setup installer + portable zip) working unchanged.

> **Why MSIX (not the Inno Setup `.exe`):** Submitting a raw Win32 `.exe` installer to the Store requires purchasing a commercial Authenticode code-signing certificate. Submitting an **MSIX** package lets Microsoft sign it automatically for free during certification.

---

## Phase 1 — Partner Center & Repo Housekeeping

### Status (2026-11-28)
- Reserved as **Light PDF Free** (Store ID `9NGK1F0MLH6K`, PFN `57690riechelmann.LightPDFFree_gvpnmk4ykwk7y`); values in `store/StoreIdentity.psd1`. The build's family-name check matches Partner Center's.
- The exe, window title and in-app name stay "LightPdf"; only the package/Start menu/Store name is "Light PDF Free".

1. **Resolve repo/URL spelling (optional, recommended before publishing):**
   - Currently the GitHub repository and Pages URL contain a typo: `LigthPDFReader` (referenced in `README.md`, `installer/LightPdf.iss`, and `docs/index.html`).
   - Decide before submitting whether to rename the GitHub repo to `LightPDFReader` (GitHub automatically redirects old URLs) so the Privacy Policy and Support URLs in Partner Center look clean.
2. Open Partner Center and reserve the app name **`LightPdf`** (or **`LightPdf Reader`** if `LightPdf` is taken).
3. From **Product management → Product identity**, record the exact values assigned by Partner Center (needed for `AppxManifest.xml`):
   - **Package/Identity/Name** (e.g. `<PublisherPrefix>.LightPdf`)
   - **Package/Identity/Publisher** (`CN=...`)
   - **Publisher display name** (`Lucas Riechelmann Ramos`)
4. Set pricing to **Free** and availability to **All markets** (Windows 10/11 Desktop).

---

## Phase 2 — Code Changes for MSIX Compatibility (Native AOT Safe)

Because `Directory.Build.props` sets `<TreatWarningsAsErrors>true</TreatWarningsAsErrors>` and `src/LightPdf.App/LightPdf.App.csproj` uses `<PublishAot>true</PublishAot>`, all new Win32 interop must use `[LibraryImport]` and remain 100% AOT/trimming safe.

### 2.1 Add package-identity helper (`src/LightPdf.Core/PackageIdentity.cs` or `src/LightPdf.App/PackageIdentity.cs`)
- Use `[LibraryImport("kernel32.dll")]` for `GetCurrentApplicationUserModelId`:
  - Returns `ERROR_SUCCESS (0)` + AUMID (`<PackageFamilyName>!App`) when running as an MSIX package.
  - Returns `APPMODEL_ERROR_NO_APPLICATION (15703)` when running unpackaged (portable or Inno Setup).
- Expose:
  - `bool IsPackaged`
  - `string? ApplicationUserModelId`

### 2.2 Adapt `.pdf` file-association UI and Default Apps link for MSIX
In MSIX, `.pdf` registration is declared in `AppxManifest.xml` (HKCU registry writes in `Registration.Register()` are virtualized and won't affect Explorer).
- **`src/LightPdf.Core/FileAssociation.cs`**:
  - Add a helper `GetSettingsUri(string? packagedAumid)`:
    - If `packagedAumid` is non-null: `ms-settings:defaultapps?registeredAUMID={Uri.EscapeDataString(packagedAumid)}`
    - Otherwise: existing `ms-settings:defaultapps?registeredAppUser=LightPdf`.
- **`src/LightPdf.App/MainWindow.axaml`**:
  - Add `x:Name="UnregisterMenuItem"` to the *"Remove LightPdf from “Open with”"* `<MenuItem>`.
- **`src/LightPdf.App/MainWindow.Integration.cs`** (and window init):
  - When `PackageIdentity.IsPackaged` is `true`:
    - Hide `UnregisterMenuItem` (Windows manages `.pdf` registration automatically on MSIX install/uninstall).
    - In `OnMakeDefaultClick`: skip calling `Registration.Register()` (already registered by the MSIX manifest), open `FileAssociation.GetSettingsUri(PackageIdentity.ApplicationUserModelId)`, and show status: *"In Settings, choose LightPdf for .pdf files."*
- Keep `--register` / `--unregister` CLI flags in `Program.cs` untouched for Inno Setup and portable builds.

### 2.3 Verify Native AOT, PDFium, printing, and single-instance under MSIX
- **Native DLLs (`pdfium.dll`, `av_libglesv2.dll`, `libSkiaSharp.dll`, `libHarfBuzzSharp.dll`)**: All live alongside `LightPdf.exe` inside the MSIX package root; verify `NativeLibrary` / P/Invoke loading works cleanly from `WindowsApps`.
- **Printing (`src/LightPdf.App/Printing/Win32Print.cs`)**: Verify the standard Windows print dialog and vector printing work under `runFullTrust`.
- **Single-instance (`src/LightPdf.Core/SingleInstance.cs`)**: Uses `Local\LightPdf-<SessionId>` mutex and `NamedPipeServerStream` (`PipeOptions.CurrentUserOnly`). Works under `runFullTrust`; verify double-clicking a second PDF opens a new tab in the running window and brings it to focus.
- **Settings & Recent files (`AppSettings.cs`, `RecentFiles.cs`, `ErrorLog.cs`)**: Stored in per-user AppData, which MSIX redirects transparently to `%LOCALAPPDATA%\Packages\<PFN>\LocalCache\...`.

---

## Phase 3 — MSIX Packaging & Build Pipeline

`tools/Publish.ps1` already builds a clean, self-contained Native AOT folder (`./publish`) and `tools/Package.ps1` already generates `LICENSE.txt` and `THIRD-PARTY-NOTICES.txt` inside `./publish`. That folder packs directly into an MSIX via Windows SDK `makeappx.exe` (installed at `C:\Program Files (x86)\Windows Kits\10\bin\10.0.26100.0\x64\makeappx.exe`).

### 3.1 Generate MSIX visual assets (`store/Assets/`)
Extend `tools/Make-Icons.ps1` (or add `tools/Make-StoreAssets.ps1`) to generate PNG assets:
- `StoreLogo.png` (50×50, plus `scale-200` 100×100)
- `Square44x44Logo.png` (44×44, plus `scale-200` 88×88, `targetsize-24_altform-unplated` 24×24, `targetsize-48_altform-unplated` 48×48)
- `Square150x150Logo.png` (150×150, plus `scale-200` 300×300)
- `Wide310x150Logo.png` (310×150, plus `scale-200` 620×300)
- `PdfDocument.png` (rendered from the same design as `src/LightPdf.App/Assets/pdf-document.ico` — MSIX file type association logos use PNG, not `.ico`)

### 3.2 Add `store/AppxManifest.xml` template
Key manifest elements:
- `<Identity Name="..." Publisher="CN=..." Version="1.0.1.0" ProcessorArchitecture="x64" />`
  - **Version rule:** Must be 4 parts ending in `.0` (`<Version>.0` from `Directory.Build.props`).
- `<TargetDeviceFamily Name="Windows.Desktop" MinVersion="10.0.17763.0" MaxVersionTested="10.0.26100.0" />`
- `<Capabilities><rescap:Capability Name="runFullTrust" /></Capabilities>`
- `<Application Id="App" Executable="LightPdf.exe" EntryPoint="Windows.FullTrustApplication">`
- `<uap:Extension Category="windows.fileTypeAssociation">` declaring:
  - `Name="pdf"`
  - `DisplayName="PDF Document"`
  - `<uap:SupportedFileTypes><uap:FileType ContentType="application/pdf">.pdf</uap:FileType></uap:SupportedFileTypes>`
  - `<uap:Logo>Assets\PdfDocument.png</uap:Logo>`

### 3.3 Add `tools/Package-Msix.ps1`
Automate the MSIX build (reusing `tools/Package.ps1`'s AOT publish + third-party notice generation):
1. Run `dotnet test`.
2. Read `<Version>` from `Directory.Build.props` and format `<Version>.0`.
3. Run `tools/Publish.ps1` and generate `LICENSE.txt` + `THIRD-PARTY-NOTICES.txt` into the staging folder (factor the shared notices logic out of `tools/Package.ps1` so both scripts stay DRY).
4. Copy `store/Assets/` and render `AppxManifest.xml` with version + identity values into `dist/msix-stage/`.
5. Generate `resources.pri` using `makepri.exe` (for scaled/unplated icons).
6. Pack with `makeappx.exe pack /d dist/msix-stage /p dist/LightPdf-<version>-x64.msix /o`.
7. Support an optional `-Install` flag that registers the staged package for local testing (`Add-AppxPackage -Register`, needs Developer Mode, no certificate).

---

### Status (done)
- Logos: `tools/Make-Icons.ps1 -StoreAssets` → `store/Assets/` (64 PNGs: scale-100…400, targetsize-16…256, unplated).
- Manifest: `store/AppxManifest.xml` with `{{...}}` placeholders; identity lives in `store/StoreIdentity.psd1` (local-test values until Partner Center gives the real ones).
- License notices: shared `tools/Write-Notices.ps1`, used by both `Package.ps1` and `Package-Msix.ps1`.
- `tools/Package-Msix.ps1 [-Install] [-SkipTests]` → `dist/LightPdf-<version>-x64.msix` (unsigned on purpose: Partner Center signs it; double-clicking it fails with 0x800B010A, that's expected). It recomputes the package family name from Name + Publisher and stops if it doesn't match Partner Center's. The default makepri config's `<packaging>` section is removed so all logo scales stay in a single `resources.pri` (split PRIs are only used by bundles).

---

## Phase 4 — Local Testing & Certification Verification

### Status (2026-11-28)
- Installed with `tools/Package-Msix.ps1 -Install` (first with a local test identity, now with the real one) and launched from Start: runs from the package, the ⋮ menu hides "Remove LightPdf from 'Open with'", and "Make LightPdf the default PDF app…" opens Settings without registry writes.
- `app.manifest` now declares PerMonitorV2 DPI awareness (WACK checks it).
- **WACK 10.0.26100 (2026-11-29): OVERALL PASS** on `57690riechelmann.LightPDFFree_1.0.1.0_x64__gvpnmk4ykwk7y`, including App manifest, Banned file analyzer, Branding, Resource Packages and DPIAwarenessValidation. Only the optional "Blocked executables" test fails, as expected: it flags string matches ("Cmd", "REG", "CDB" inside LightPdf.exe, pdfium.dll and av_libglesv2.dll) and the `CreateProcessW` / `ShellExecuteExW` imports that .NET's `Process.Start` uses to open Settings and the browser. Nothing to fix.
- Still to do: the manual checklist below. WACK needs an **admin** shell if it's rerun:
  - `& "${env:ProgramFiles(x86)}\Windows Kits\10\App Certification Kit\appcert.exe" reset`
  - `& "${env:ProgramFiles(x86)}\Windows Kits\10\App Certification Kit\appcert.exe" test -packagefullname <PackageFullName> -reportoutputpath C:\Git\LightPDFReader\dist\wack.xml`
  - Test the *installed* package (`57690riechelmann.LightPDFFree_1.0.1.0_x64__gvpnmk4ykwk7y`). A "Blocked executables" FAIL is optional and can be ignored; everything else must be PASS or WARNING.
- Remove the test install before installing from the Store (same identity): `Get-AppxPackage 57690riechelmann.LightPDFFree | Remove-AppxPackage`.

Install the package locally on Windows 11 and test:
- [ ] Clean install via double-click / `Add-AppxPackage`.
- [ ] Cold startup speed and rendering of multi-page PDFs (verify ANGLE/Skia/PDFium DLLs load cleanly).
- [ ] Text selection, `Ctrl+C` copy, `Ctrl+F` search, zoom, fit width/page, and `Ctrl+I` night mode.
- [ ] Password-protected PDF prompt.
- [ ] `Ctrl+P` printing via Windows print dialog (including Microsoft Print to PDF).
- [ ] Open `.pdf` via Explorer *"Open with"* and double-click (after setting default in Windows Settings).
- [ ] Click **⋮ → Make LightPdf the default PDF app…** — verify Windows 11 opens straight to LightPdf's Default Apps page and *"Remove LightPdf from 'Open with'"* is hidden.
- [ ] Double-click a second `.pdf` while running — verify single-instance opens a new tab and brings the window to front.
- [ ] Reopen app after closing — verify recent files and resume-where-you-left-off work.
- [x] Run **Windows App Certification Kit (WACK)** against the installed package and confirm all tests pass.
- [ ] Uninstall and verify Start menu and `.pdf` *"Open with"* entries are cleanly removed.

---

## Phase 5 — Store Listing Assets & Privacy Policy

### Status (done, 2026-11-28)
- `docs/privacy.html` written and linked from the website footer (push before filling Partner Center, then check it returns 200).
- All listing text, the runFullTrust justification (412 of 500 characters), certification notes and IARC answers are in `store/listing.md`.
- Four 1920×1080 screenshots in `store/screenshots/`, made by `tools/Make-StoreScreenshots.ps1`: Debug build, throwaway data folder (`LIGHTPDF_DATA_DIR`, Debug only), demo PDF from `tools/site/sample.html`, driven by UI Automation and a Debug-only `--find` option. The existing website screenshots (1252×1039) are too narrow for the Store (min 1366 wide).

1. **Privacy Policy (`docs/privacy.html`)**:
   - Add a concise static page on GitHub Pages stating that LightPdf makes **zero network requests**, has no accounts/cloud/telemetry, and stores only local settings and recent-file history on the user's device.
2. **Screenshots** (1366×768 or 1920×1080 PNG):
   - Use/refresh light and dark screenshots from `docs/assets/` (add night-mode color inversion and multi-tab search screenshots to highlight features).
3. **Store listing copy**:
   - **Category:** Productivity (or Utilities & tools)
   - **Short description:** A fast, minimal PDF reader for Windows. Opens instantly (~0.3 s) with tabs, search, vector printing, and night mode — no accounts, no ads, no telemetry.
   - **Keywords (up to 7):** `pdf reader`, `pdf viewer`, `fast pdf`, `lightweight pdf`, `free pdf reader`, `dark mode pdf`, `pdf`
   - **Notes for certification:** Note that `runFullTrust` is required for a Native AOT Win32/Avalonia desktop PDF reader using PDFium and Win32 vector printing (`PrintDlgW`/GDI) on user-selected local PDF files.
4. **Support / donations:**
   - The app's **⋮ → Support LightPdf (buy me a coffee)…** menu item and the About message open `https://buymeacoffee.com/lucasriechelmann` in the user's browser (only on click; the app itself still makes no network requests).
   - List it under *Additional information* in Partner Center, and mention it in the certification notes: an optional, external tip link — no features are locked behind it and nothing is sold in-app.
   - GitHub shows a **Sponsor** button via `.github/FUNDING.yml`; README and the website footer link to the same page.
5. **Age rating:** Complete IARC questionnaire (offline document viewer → Everyone / 3+).

---

## Phase 6 — Submit & Ongoing Releases

### Status (2026-11-29): submitted, In certification
- Submission 1 (`LightPdf-1.0.1-x64.msix`, v1.0.1.0) submitted for certification on 2026-11-29; publishes automatically when it passes (usually hours, up to 3 business days).
- Partner Center: Free, all markets, public; Productivity; privacy/website/support URLs; IARC Everyone/3+; English (US) listing with 12 features, 7 keywords, 4 captioned screenshots; runFullTrust justification (412/500); certification notes on Additional Testing Information.
- Once live: add the "Get it from Microsoft" badge (Store ID `9NGK1F0MLH6K`) to `README.md` and `docs/index.html`, and remove the local test install before installing from the Store.

1. Upload `dist/LightPdf-<version>-x64.msix` in Partner Center and submit for certification.
2. Once live, add a **"Get it from Microsoft"** badge to `README.md` and `docs/index.html` alongside the installer and portable zip links.
3. For future releases:
   - Bump `<Version>` in `Directory.Build.props`.
   - Run `tools/Package.ps1` (GitHub Release) and `tools/Package-Msix.ps1` (Store).
   - Upload the new `.msix` to Partner Center (or automate later via `msstore-cli`).

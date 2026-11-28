# Microsoft Store listing: Light PDF Free

Store ID 9NGK1F0MLH6K. The Store name is "Light PDF Free"; the app calls itself LightPdf.

Source of truth for what goes into Partner Center (English (United States) listing). Paste from here.

## Properties

- **Category:** Productivity (subcategory: none)
- **Privacy policy URL:** https://lucasriechelmann.github.io/LigthPDFReader/privacy.html
- **Website:** https://lucasriechelmann.github.io/LigthPDFReader/
- **Support contact info:** https://github.com/lucasriechelmann/LigthPDFReader/issues
- **Phone / address:** leave empty
- **Tested for accessibility:** leave unticked (no Narrator pass yet)

## Description

Light PDF Free (LightPdf) is a fast, minimal PDF reader for Windows. It opens a document in about a third of a second and does only what a reader should: read, find, copy and print. No accounts, no cloud, no sign-up prompts, no ads and no telemetry.

Read: continuous scrolling, smooth zoom, fit width or fit page, and tabs for several documents. Each file reopens at the page and zoom where you left it.

Find: search the whole document as you type. Phrases match even when they wrap across lines. Select text with the mouse and copy it.

Print: the standard Windows print dialog. Pages go to the printer as vectors, so text stays sharp at any printer resolution.

Night reading: invert page colors for light-on-dark reading, with light, dark or follow-Windows themes for the app itself.

Why it feels fast: LightPdf is compiled ahead of time into native code, so there is no warm-up when it starts. Pages are drawn by PDFium, the PDF engine inside Chrome, on a background thread, and only the pages you can see are rendered, which keeps a 400-page manual as quick to scroll as a single letter.

Private by design: LightPdf makes no network requests of its own. Your settings and recent-file list stay on your PC.

LightPdf is free and open source (MIT): https://github.com/lucasriechelmann/LigthPDFReader. If it saves you time, there's an optional "buy me a coffee" link in the menu; nothing is locked behind it.

## Short description

A fast, minimal PDF reader for Windows. Opens instantly (~0.3 s) with tabs, search, vector printing and night mode. No accounts, no ads, no telemetry.

## Product features (≤20, ≤200 characters each)

1. Opens PDFs in about 0.3 seconds: native code, no warm-up
2. Continuous scrolling, smooth zoom, fit width and fit page
3. Tabs for several documents; each reopens where you left it
4. Search as you type; phrases match across line breaks
5. Select text with the mouse and copy it
6. Vector printing through the standard Windows print dialog
7. Night reading: invert page colors for light-on-dark text
8. Light, dark, or follow-Windows theme
9. Password-protected PDFs supported
10. Keyboard shortcuts for everything (Ctrl+O, Ctrl+F, Ctrl+P, Ctrl+G, Ctrl+I)
11. No accounts, no ads, no telemetry, no network requests
12. Free and open source (MIT)

## Keywords (7, ≤40 characters each, ≤21 words total)

1. pdf reader
2. pdf viewer
3. fast pdf
4. lightweight pdf
5. free pdf reader
6. dark mode pdf
7. pdf

(13 words total.)

## Screenshots (Desktop, 1920×1080, in this order)

Made by `tools/Make-StoreScreenshots.ps1` into `store/screenshots/`.

| File | Caption |
| --- | --- |
| `1-light.png` | The whole page at a glance with Fit page |
| `2-dark.png` | Dark theme, pages sized to the window with Fit width |
| `3-night.png` | Night reading: page colors inverted for reading in the dark |
| `4-search.png` | Find as you type, with every match highlighted |

## Store logos

- **1:1 box art / app tile icon (300×300 / 150×150):** optional; Windows uses the package logos.
- The package already carries the tile and taskbar logos (`store/Assets`).

## Copyright and trademark info

Copyright (c) 2026 Lucas Riechelmann Ramos

## What's new in this version

Leave blank for the first submission.

## Submission options: restricted capability justification (runFullTrust, max 500 characters)

LightPdf is a native desktop PDF reader (Avalonia UI, compiled with .NET Native AOT, PDF rendering by PDFium). It needs runFullTrust to run as a regular Win32 desktop app: it opens local PDF files the user chooses, prints through the Win32 print dialog and GDI so pages print as vectors, and uses a named pipe so double-clicking a second PDF opens it as a tab in the running window. It makes no network requests.

(Under 500 characters: check `textarea.value.length` after pasting.)

## Notes for certification (Additional testing information, max 6000 characters)

LightPdf is a free, offline PDF reader. No sign-in or test account is needed.

To test: open any PDF from the Open button, the Recent list, drag and drop, or by double-clicking a .pdf file after choosing LightPdf in Settings > Apps > Default apps (the ⋮ menu item "Make LightPdf the default PDF app…" opens that page). Ctrl+F searches, Ctrl+P prints, Ctrl+I toggles night reading.

The app makes no network requests. The ⋮ menu item "Support LightPdf (buy me a coffee)…" and a button on the About message open https://buymeacoffee.com/lucasriechelmann in the default browser. It is an optional tip link: no features are locked behind it and nothing is sold in the app.

runFullTrust is used because LightPdf is a native Win32 desktop app (see the justification).

## Age rating (IARC questionnaire)

- Category: All Other App Types
- Every question: **No** (no violence, sex, language, controlled substances, gambling, user interaction/sharing, location sharing, digital purchases, unrestricted internet)
- Expected rating: Everyone / 3+
- The IARC Terms checkbox attests to the publisher's age of majority: **the publisher ticks it**.

## Pricing and availability

- Base price: Free
- Markets: all
- Visibility: public

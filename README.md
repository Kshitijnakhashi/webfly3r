# webfly3r

All-in-one Antigravity (`agy`) skill for Windows & VM screen inspection, mouse & keyboard automation, window management, path extraction, and image OCR/text extraction.

## Features

- **Browser-Priority Launcher (`-Mode open-url`):** Automatically opens URLs in **Google Chrome** first, falling back to **Microsoft Edge** on Windows (or **Safari** on macOS), and brings the browser window cleanly to the foreground.
- **Screen & VM Reading (`screen_control.ps1`):** Lists monitors and visible windows (including VMware / VirtualBox / Hyper-V / RDP) and captures DPI-aware screenshots with an optional absolute pixel coordinate grid.
- **OCR Text Finder (`-Mode find-text`):** Uses Windows built-in WinRT OCR to return exact `(centerX, centerY)` pixel coordinates of visible words or phrases on screen or inside a VM.
- **UI Automation Inspector (`-Mode ui-tree`):** Reads native Windows controls, button names, field values (with passwords automatically redacted), and bounding boxes.
- **Mouse & Keyboard Automation:** Hover, left/right/middle/double/triple-click, click-and-drag text selection, scroll wheel, keyboard shortcuts, instant clipboard paste (`-PasteText`), typing (`-Text`), and clipboard read (`-CopyAfter` / `-ReadClipboard`).
- **Smart Wait & Visual Diff:** Wait until screen pixels change or target text appears/disappears (`-Mode wait`), plus before/after pixel diff cropping (`-Diff`).
- **Window Controls & File Upload:** Focus, restore, minimize, maximize, or visually locate & click a window's Close (`✕`) button (`-Mode window`), plus paperclip/pin file upload workflow.
- **Path Finder / Extractor (`-Mode get-path`):** Extracts Windows, UNC, macOS, and Linux paths or URLs via File Explorer COM, `Ctrl+L` → `Ctrl+C`, or visual address-bar capture.
- **Image OCR / Text Extractor (`image_ocr.ps1` + `pillow_helper.py`):** Extracts text and tables from `.png`, `.jpg`, `.jpeg`, `.webp`, `.bmp`, `.tif`/`.tiff`, and `.gif` files or folders into plain text, Markdown, JSON, or CSV.

## Installation (Antigravity / `agy`)

Clone directly into your global skills directory:

```powershell
git clone https://github.com/Kshitijnakhashi/webfly3r.git "$env:USERPROFILE\.gemini\config\skills\webfly3r"
```

Or clone anywhere and register its parent folder in `~/.gemini/config/skills.json`:

```json
{
  "entries": [
    { "path": "~/path/to/parent-folder-containing-webfly3r" }
  ]
}
```

Then start a new `agy` session and invoke `/webfly3r` (or prompt naturally).

## Configuration (`.env`)

Copy `.env_example` to `.env` in the skill root to customize defaults (preferred browser, VM delays, grid spacing, OCR language, temp directories) without editing any scripts:

```powershell
cd "$env:USERPROFILE\.gemini\config\skills\webfly3r"
Copy-Item .env_example .env
```

* Explicit CLI flags always override `.env` values.
* `.env` is listed in `.gitignore` so local settings stay private and are never committed to Git.

## Requirements

- Windows 10/11 (PowerShell 5.1+, built-in WinRT OCR & .NET UI Automation)
- Optional: Python 3 with Pillow (`pip install pillow`) for `.webp` / `.gif` OCR conversion, upscaling, enhancement, and tall-image tiling.

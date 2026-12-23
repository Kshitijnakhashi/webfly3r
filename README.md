# webfly3r

Single unified skill for **Antigravity (`agy`)** and **OpenAI Codex** providing Windows & VM screen inspection, mouse & keyboard automation, window management, path extraction, and offline image OCR/text extraction.

## Directory Structure

```text
webfly3r/
├── SKILL.md                    # Unified skill instructions (Antigravity + Codex)
├── README.md                   # Setup and usage overview
├── LICENSE
├── .env_example                # Local configuration template (copy to .env)
├── .gitignore
├── agents/
│   └── openai.yaml             # Codex skill UI metadata
├── references/
│   └── windows-cli.md          # Detailed CLI flags, task scratch dirs & cleanup
└── scripts/
    ├── doctor.ps1              # Non-invasive environment & dependency check
    ├── runtime.ps1             # Safe scratch-root & symlink-safe cleanup helpers
    ├── screen_control.ps1      # Screen capture, OCR find-text, UIA, input, windows, paths
    ├── image_ocr.ps1           # Offline batch image OCR & preprocessing
    └── pillow_helper.py        # Optional Pillow helper (WebP/GIF, scaling, tiling)
```

## Features

- **Environment Diagnostics (`doctor.ps1`):** Non-invasively checks Windows PowerShell, WinRT OCR languages, Python/Pillow availability, and `.env` presence without touching the desktop.
- **Browser-Priority Launcher (`-Mode open-url`):** Validates HTTP/HTTPS URLs, opens **Google Chrome** first (falling back to **Microsoft Edge** on Windows or **Safari** on macOS), and focuses the browser window.
- **Screen & VM Reading (`screen_control.ps1`):** Lists monitors and visible windows (including VMware / VirtualBox / Hyper-V / RDP) and captures DPI-aware screenshots with an optional absolute pixel coordinate grid.
- **OCR Text Finder (`-Mode find-text`):** Uses Windows built-in WinRT OCR to return exact `(centerX, centerY)` pixel coordinates of visible words or phrases on screen or inside a VM.
- **UI Automation Inspector (`-Mode ui-tree`):** Reads native Windows controls, button names, field values (with passwords automatically redacted), and bounding boxes.
- **Mouse & Keyboard Automation:** Hover, left/right/middle/double/triple-click, click-and-drag text selection, scroll wheel, keyboard shortcuts, instant clipboard paste (`-PasteText`), typing (`-Text`), and clipboard read (`-CopyAfter` / `-ReadClipboard`).
- **Smart Wait & Visual Diff:** Wait until screen pixels change or target text appears/disappears (`-Mode wait`), plus before/after pixel diff cropping (`-Diff`).
- **Window Controls & File Upload:** Focus, restore, minimize, maximize, or visually locate & click a window's Close (`✕`) button (`-Mode window`), plus paperclip/pin file upload workflow.
- **Path Finder / Extractor (`-Mode get-path`):** Extracts Windows, UNC, macOS, and Linux paths or URLs via File Explorer COM, `Ctrl+L` → `Ctrl+C`, or visual address-bar capture.
- **Image OCR / Text Extractor (`image_ocr.ps1` + `pillow_helper.py`):** Extracts text and tables from `.png`, `.jpg`, `.jpeg`, `.webp`, `.bmp`, `.tif`/`.tiff`, and `.gif` files or folders into JSON, plain text, Markdown, or CSV.
- **Safe Cleanup (`runtime.ps1`):** Restricts `-Mode clean` to generated image files strictly inside `%TEMP%\webfly3r-screen` and `%TEMP%\webfly3r-ocr`, refusing symlinks/junctions and leaving source/custom files intact.

## Installation

The exact same `webfly3r/` folder works directly in both Antigravity and Codex.

### Antigravity (`agy`)

Clone into your global Antigravity skills directory:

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

### OpenAI Codex

Clone into your global Codex skills directory (or a project's `.agents/skills/webfly3r`):

```powershell
git clone https://github.com/Kshitijnakhashi/webfly3r.git "$env:USERPROFILE\.codex\skills\webfly3r"
```

Then start a new session and invoke `/webfly3r` (Antigravity) or `$webfly3r` (Codex).

## Configuration (`.env`)

Copy `.env_example` to `.env` in the `webfly3r` skill root (next to `SKILL.md`) to customize defaults (preferred browser, VM delays, grid spacing, OCR language, temp directories) without editing any scripts:

```powershell
Copy-Item .env_example .env
```

* Explicit CLI flags always override `.env` values.
* `.env` is listed in `.gitignore` so local settings stay private and are never committed to Git. Never store secrets in `.env`.

## Verify Setup

Run the non-invasive compatibility check:

```powershell
powershell.exe -NoProfile -STA -File ".\scripts\doctor.ps1"
```

## Requirements

- Windows 10/11 (Windows PowerShell 5.1+, built-in WinRT OCR & .NET UI Automation)
- Optional: Python 3 with Pillow (`pip install pillow`) for `.webp` / `.gif` OCR conversion, upscaling, enhancement, and tall-image tiling.

---
name: webfly3r
description: >-
  All-in-one Windows & VM screen inspector, OCR text-finder & smart waiter,
  UI Automation inspector, mouse & keyboard automation (hover, click,
  double-click, triple-click, right-click, drag-select text, scroll, shortcuts,
  instant paste, clipboard copy, typing, visual diff), path finder/extractor
  (Windows, macOS, and Linux paths via Explorer COM, Ctrl+L/Ctrl+C, or visual
  reading), window controls (focus, minimize, maximize, restore, and
  finding/clicking a window's Close button), and image OCR/text extractor (PNG,
  JPG, JPEG, WEBP, BMP, TIFF, GIF files or folders into text, Markdown, JSON, or
  CSV). Use when the user asks to read their screen or VM window, find/click/hover
  text or UI controls, wait for screen changes or text, get a folder path or URL,
  select/copy/paste text, close/minimize/maximize/focus a window, or extract
  text/tables from image files or folders.
---

# WebFly3r — Unified Screen, Mouse, Window & Image OCR Skill

`webfly3r` is a portable Windows & VM automation and OCR toolkit with zero
third-party dependencies beyond Windows built-ins (+ Python Pillow for WebP/tiling).

## Resolving Helper Scripts (Git-Portable)

All helper scripts live in `./scripts/` relative to this `SKILL.md` directory
(globally at `$env:USERPROFILE\.gemini\config\skills\webfly3r\scripts\`):

* `./scripts/screen_control.ps1` — Screen capture, OCR text-finder, smart wait,
  UI Automation tree, hover, click, drag, scroll, keys/paste, visual diff,
  window controls, and path extraction.
* `./scripts/image_ocr.ps1` + `./scripts/pillow_helper.py` — Image inventory,
  offline WinRT OCR, WebP/EXIF normalization, upscaling, enhancement, and tiling.

In PowerShell commands below, set `$wf` to the `scripts/` folder next to this
`SKILL.md` (default: `$wf = "$env:USERPROFILE\.gemini\config\skills\webfly3r\scripts"`).

### Local `.env` Configuration
Both `screen_control.ps1` and `image_ocr.ps1` automatically load defaults from
`./.env` (copied from `./.env_example`) if present—covering preferred/fallback
browser (`WEBFLY3R_PREFERRED_BROWSER`, `WEBFLY3R_FALLBACK_BROWSER`,
`WEBFLY3R_BROWSER_PATH`), VM timing delays, grid step, crop size, OCR language,
and temp output paths. Explicit CLI flags always override `.env` values. `.env`
is gitignored; only `.env_example` is committed to Git.

## Browser Preference Rule (ALWAYS FOLLOW)

When opening a website or performing browser-based tasks:
1. **Windows:** Always use **Google Chrome** first. If Google Chrome is not
   installed, fall back to **Microsoft Edge** (if available), then the system
   default browser. Use `-Mode open-url` to enforce this automatically and focus
   the browser window:
   ```powershell
   $wf = "$env:USERPROFILE\.gemini\config\skills\webfly3r\scripts"
   powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\screen_control.ps1" -Mode open-url -Url "https://example.com/" -DelayMs 3000
   ```
2. **macOS (host or macOS VM):** Always use **Google Chrome** first
   (`open -a "Google Chrome" "<url>"`); if Google Chrome is not installed, use
   **Safari** (`open -a "Safari" "<url>"`).
3. **Always focus the browser window** (e.g., `-WindowTitle "Google Chrome" -FocusWindow`)
   before running `find-text`, `wait`, `hover`, or `click` so the agent does not
   accidentally read or click the terminal window instead of the browser.

---

## Part 1: Finding & Inspecting Elements (`screen_control.ps1`)

All coordinates are **DPI-aware physical screen pixels**.

### 1. Discover displays & open windows
```powershell
$wf = "$env:USERPROFILE\.gemini\config\skills\webfly3r\scripts"
powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\screen_control.ps1" -Mode info
# Add -IncludeMinimized to list minimized windows too
```

### 2. Find exact `(X, Y)` coordinates of text on screen or inside a VM (`find-text`)
Prefer `-Mode find-text` before hovering/clicking any labeled button, link, or
menu item—it uses Windows WinRT OCR to return exact pixel centers (`centerX`,
`centerY`) in under a second:
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\screen_control.ps1" -Mode find-text -Query "Export CSV"
powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\screen_control.ps1" -Mode find-text -WindowTitle "VMware" -Query "Download" -MarkMatches
```
*(Add `-Exact` for exact word/phrase matching.)*

### 3. Inspect native Windows UI elements directly (`ui-tree`)
For host Windows apps, dialogs, browsers, or File Explorer, query Windows UI
Automation directly for button names, input field values (passwords are
automatically redacted as `[REDACTED_PASSWORD]`), and exact centers:
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\screen_control.ps1" -Mode ui-tree -WindowTitle "Notepad" -Query "Save"
```

### 4. Capture the screen or VM window with a coordinate grid (`capture`)
Use when targeting icons, graphics, or unlabeled controls (or to visually read
the screen):
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\screen_control.ps1" -Mode capture -Grid
powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\screen_control.ps1" -Mode capture -WindowTitle "VMware" -Grid
powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\screen_control.ps1" -Mode capture -Monitor 1 -Grid
powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\screen_control.ps1" -Mode capture -AllMonitors -Grid
```
Call `read_file` on `image` with `ImageOptions: { MediaResolution: "high" }`.

---

## Part 2: Hover, Click, Drag, Scroll, Keys, Paste & Wait

### 1. Hover (read-only; reveals tooltips/hover cards/menus)
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\screen_control.ps1" -Mode hover -X 840 -Y 420 -DelayMs 700 -Diff
```
Inspect `cropImage`, `diff.diffCropImage`, or `fullImage` via `read_file`.

### 2. Click, double-click, triple-click, drag-select & scroll
```powershell
# Left / Double (word) / Triple (line or field) / Right click
powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\screen_control.ps1" -Mode click -X 840 -Y 420 -Diff
powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\screen_control.ps1" -Mode click -X 840 -Y 420 -Double
powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\screen_control.ps1" -Mode click -X 840 -Y 420 -Triple -CopyAfter
powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\screen_control.ps1" -Mode click -X 840 -Y 420 -Button right

# Select ALL text in a field/page and copy it into JSON clipboardText
powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\screen_control.ps1" -Mode click -X 600 -Y 350 -SelectAll -CopyAfter

# Click-and-drag across a text range (add -CopyAfter to copy & return text)
powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\screen_control.ps1" -Mode drag -X 320 -Y 410 -EndX 980 -EndY 480 -CopyAfter

# Dry-run (verify cursor aim without clicking)
powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\screen_control.ps1" -Mode click -X 840 -Y 420 -DryRun -MarkCursor

# Scroll (negative = down, positive = up; 120 = 1 wheel notch)
powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\screen_control.ps1" -Mode scroll -X 960 -Y 540 -Delta -360 -Diff
```

### 3. Keyboard shortcuts, instant paste, typing & clipboard read (`keys`)
* Prefer **`-PasteText`** (instant clipboard + `Ctrl+V`) for long text, paths,
  or URLs (add `-RestoreClipboard` to preserve prior clipboard).
* Use **`-Text`** (character-by-character virtual keys) as fallback for VMs
  without shared clipboard.
```powershell
# Instant paste into a field (click -> Ctrl+A -> Ctrl+V)
powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\screen_control.ps1" -Mode keys -X 600 -Y 350 -SelectAll -PasteText "C:/datadrive/media/myfolder" -RestoreClipboard

# Send shortcut / read clipboard without capturing screenshot
powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\screen_control.ps1" -Mode keys -Shortcut "ctrl+c" -ReadClipboard -NoCapture

# Character-by-character typing (VM fallback)
powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\screen_control.ps1" -Mode keys -X 600 -Y 350 -Text "hello" -Diff
```

### 4. Wait until the screen changes or target text appears/disappears (`wait`)
Use after triggering slow page loads, downloads, or VM operations instead of
blindly sleeping:
```powershell
# Wait up to 20s for visual change (>= 1% of pixels changed)
powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\screen_control.ps1" -Mode wait -WaitFor change -TimeoutSec 20 -ChangeThreshold 1.0

# Wait until text appears (returns exact centerX/centerY matches too!) or disappears
powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\screen_control.ps1" -Mode wait -WaitFor text -Query "Download complete" -TimeoutSec 30
powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\screen_control.ps1" -Mode wait -WaitFor text-gone -Query "Loading" -TimeoutSec 30 -WindowTitle "VMware"
```

### 5. Visual Diff flag (`-Diff`)
Add `-Diff` to `hover`, `click`, `scroll`, or `keys` to compute exact changed
pixels (`diff.changed`, `diff.changedPercent`) and automatically save a tight
crop of **just what changed** (`diff.diffCropImage`)—ideal for catching subtle
tooltips, toast notifications, or verifying a click worked in a VM.

---

## Part 3: Window Controls & Path Extraction

### 1. Closing, Minimizing, Maximizing, or Focusing a Window
When prompted to **close a window**, visually locate its Close (`✕`) button and
click it:
1. **Host Windows window:** Capture a zoomed 360×140 top-right title-bar grid
   (50px steps) showing `—`, `□`, and `✕`:
   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\screen_control.ps1" -Mode window -WindowTitle "<title>" -WindowAction locate-buttons
   ```
   Read `buttonsImage` via `read_file`, pinpoint `✕`, click it with `-Mode click`,
   and verify via post-click screenshot.
2. **Window inside a VM (or custom dialog):** Capture the VM with `-Grid`, find
   the target window's `✕` button, click it, and verify.
3. **Unsaved changes:** If a "Save changes?" confirmation appears, **stop and
   ask the user** before clicking Save or Don't Save.
4. **Other host window actions:** `-Mode window -WindowTitle "<title>" -WindowAction`
   supports `focus`, `restore`, `minimize`, `maximize`, and `close` (`WM_CLOSE`
   fallback).

### 2. Finding & Extracting Folder Paths / URLs (Windows, macOS & Linux)
Supports `C:\...`, `C:/...`, `\\server\share`, `/Users/...`, `/Volumes/...`,
`/home/...`, and URLs:
* **Host Windows File Explorer (instant, no focus stealing):**
  ```powershell
  powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\screen_control.ps1" -Mode get-path -PathMethod explorer
  ```
* **Browsers & Windows / Linux VMs (`Ctrl+L` → `Ctrl+C` + zoomed top-bar fallback):**
  ```powershell
  powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\screen_control.ps1" -Mode get-path -WindowTitle "Chrome" -PathMethod ctrl-l
  powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\screen_control.ps1" -Mode get-path -WindowTitle "VMware" -X 600 -Y 300 -PathMethod ctrl-l
  ```
* **macOS VMs or VMs without shared clipboard:** Use `-PathMethod visual` and
  read `addressBarImage` via `read_file`. *(Never send `win+l` from a Windows
  host—Windows intercepts `Win+L` and locks the host PC.)*
* **Navigate to a path:** Send `ctrl+l` + `-PasteText` (or `-Text`) + `enter`.

### 3. Uploading Files (📎 Pin / Paperclip / Upload Icon → OS File Picker)
When the user asks to click an **Upload / Attach / Pin (📎)** icon and upload a
file (on host Windows or inside a VM):
1. **Locate the Upload / Pin icon:**
   * Try `-Mode ui-tree -Query "Attach"` (or `"Upload"`) on host apps/browsers
     first—icon-only buttons often expose an accessible name like `"Attach files"`.
   * Or try `-Mode find-text -Query "Upload"` if the button has visible text.
   * For an unlabeled paperclip/pin/plus icon (or inside a VM), capture with
     `-Mode capture -Grid` (and zoom/refine if small) and visually locate the
     pin icon's `(X, Y)` via `read_file`.
2. **Click the pin/upload icon** with `-Mode click -X <x> -Y <y> -Diff`, then
   wait for the OS file-picker dialog (`-Mode wait -WaitFor text -Query "Open"`
   or `-WaitFor change`).
3. **Select the file cleanly without hunting through folders:**
   In Windows / Linux file-picker dialogs, focus the **"File name:"** box (it is
   usually already focused, or click it via `ui-tree` / `find-text` / `-Grid`),
   then paste or type the full file path and press Enter:
   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\screen_control.ps1" -Mode keys -SelectAll -PasteText "C:\path\to\file.pdf" -RestoreClipboard -NoCapture
   powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\screen_control.ps1" -Mode keys -Shortcut "enter" -Diff
   ```
   *(Use `-Text` instead of `-PasteText` inside a VM without shared clipboard.)*
4. **Verify** the upload started/completed via the post-action screenshot or
   `-Mode wait`.

---

## Part 4: Image Text Extraction & OCR (`image_ocr.ps1`)

Supports `.png`, `.jpg`, `.jpeg`, `.webp`, `.bmp`, `.tif`, `.tiff`, `.gif`
(single file or folder with `-Recurse`):
```powershell
# List & inspect images
powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\image_ocr.ps1" -Mode list -Path "<file-or-folder>"

# Fast offline batch OCR (json | text | markdown | csv; optional -OutFile, -Recurse, -Scale 2.0, -Enhance)
powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\image_ocr.ps1" -Mode ocr -Path "<file-or-folder>" -Format csv -OutFile "<out.csv>"

# Preprocess/tile tall or blurry images for high-res vision reading
powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\image_ocr.ps1" -Mode prepare -Path "<image.webp>" -Scale 2.0 -Enhance -TileHeight 1600
```
* For 1–5 complex images, tables, receipts, or handwriting, prefer `read_file`
  with `ImageOptions: { MediaResolution: "high" }` (using `-Mode prepare` first
  for tall/blurry/rotated images).
* For large folders, run `-Mode ocr` and fall back to `read_file` on any noisy
  file.

---

## Part 5: Cleanup (REQUIRED after finishing)

Always delete temporary screenshots and prepared image tiles for privacy:
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\screen_control.ps1" -Mode clean
powershell -NoProfile -ExecutionPolicy Bypass -File "$wf\image_ocr.ps1" -Mode clean
```

---

## Safety & Guardrails
1. **Explicit intent for actions:** Never click, drag, scroll, type, paste, or
   close/minimize/maximize a window unless the user explicitly asks to interact.
2. **Confirm destructive/sensitive actions:** Always ask before clicking Delete,
   Send, Submit, Purchase, Uninstall, security/permission prompts, or "Save
   changes?" dialogs.
3. **No CAPTCHA or security bypass:** Never click through, read, or solve
   CAPTCHAs, "verify you are human" / anti-bot challenges, or access controls.
4. **VM screen-capture protection:** If a VM/VDI captures completely black,
   inform the user instead of retrying in a loop.
5. **Privacy & secrets:** Never save screenshots or credentials in Git, never
   type/paste passwords or API keys via `-Text` / `-PasteText`, and always run
   `-Mode clean` after reading.

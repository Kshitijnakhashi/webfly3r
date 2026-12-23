# Windows CLI Reference

Use these examples only when authorized to run local Windows scripts and when the environment permits it. Prefer first-party computer-use or browser tools where provided. Commands assume `$wf` is the `scripts/` folder inside the directory containing `SKILL.md`.

## Setup

```powershell
# Resolve $wf to the scripts/ folder next to SKILL.md (for example):
# Antigravity: $wf = "$env:USERPROFILE\.gemini\config\skills\webfly3r\scripts"
# Codex:       $wf = "$env:USERPROFILE\.codex\skills\webfly3r\scripts"

powershell.exe -NoProfile -STA -File "$wf\doctor.ps1"
$taskId = [Guid]::NewGuid().ToString('N')
$screenDir = Join-Path (Join-Path $env:TEMP 'webfly3r-screen') $taskId
$ocrDir = Join-Path (Join-Path $env:TEMP 'webfly3r-ocr') $taskId
```

`doctor.ps1` reports compatibility only; an interactive-session flag does not prove desktop access. A local `.env` in the skill root (next to `SKILL.md`) can be copied from `.env_example`; explicitly supplied flags always take precedence. Do not put secrets in `.env`.

## Inspect and locate

```powershell
powershell.exe -NoProfile -STA -File "$wf\screen_control.ps1" -Mode info
powershell.exe -NoProfile -STA -File "$wf\screen_control.ps1" -Mode ui-tree -WindowTitle 'Notepad' -Query 'Save' -OutDir $screenDir
powershell.exe -NoProfile -STA -File "$wf\screen_control.ps1" -Mode find-text -WindowTitle 'Notepad' -Query 'Save' -Exact -MarkMatches -OutDir $screenDir
powershell.exe -NoProfile -STA -File "$wf\screen_control.ps1" -Mode capture -WindowTitle 'Notepad' -Grid -OutDir $screenDir
```

Parse the JSON result. `image`, `annotatedImage`, `cropImage`, `fullImage`, `buttonsImage`, `addressBarImage`, and `diff.diffCropImage` are local file paths; inspect them with the agent's image-reading tool (e.g., `read_file` with high resolution in Antigravity, or the authorized local-image viewer in Codex). `matches` returns absolute text coordinates and `bounds` indicates the captured area's origin. Do not mistake window-relative pixels for absolute desktop coordinates.

## Authorized input

Replace sample coordinates and titles with current, observed values. Verify focus and target bounds immediately before acting. Hover and dry-run can still move the cursor. Use `-RestoreClipboard` when pasting and avoid clipboard reads unless needed and authorized.

```powershell
powershell.exe -NoProfile -STA -File "$wf\screen_control.ps1" -Mode hover -X 840 -Y 420 -WindowTitle 'Notepad' -Diff -OutDir $screenDir
powershell.exe -NoProfile -STA -File "$wf\screen_control.ps1" -Mode click -X 840 -Y 420 -WindowTitle 'Notepad' -Diff -OutDir $screenDir
powershell.exe -NoProfile -STA -File "$wf\screen_control.ps1" -Mode drag -X 320 -Y 410 -EndX 980 -EndY 480 -WindowTitle 'Notepad' -OutDir $screenDir
powershell.exe -NoProfile -STA -File "$wf\screen_control.ps1" -Mode scroll -X 960 -Y 540 -Delta -360 -WindowTitle 'Notepad' -Diff -OutDir $screenDir
powershell.exe -NoProfile -STA -File "$wf\screen_control.ps1" -Mode keys -WindowTitle 'Notepad' -PasteText 'Example' -RestoreClipboard -OutDir $screenDir
powershell.exe -NoProfile -STA -File "$wf\screen_control.ps1" -Mode wait -WaitFor text -Query 'Complete' -WindowTitle 'Notepad' -TimeoutSec 15 -OutDir $screenDir
```

Other input flags: `-Double`, `-Triple`, `-Button right`, `-SelectAll`, `-CopyAfter`, `-DryRun`, `-MarkCursor`, `-Shortcut`, `-Text`, `-ReadClipboard`, `-NoCapture`, `-RestoreCursor`, `-FocusWindow`. Wait supports `change`, `text`, and `text-gone`; check its JSON result rather than relying only on the exit code.

## Windows and paths

```powershell
powershell.exe -NoProfile -STA -File "$wf\screen_control.ps1" -Mode window -WindowTitle 'Notepad' -WindowAction locate-buttons -OutDir $screenDir
powershell.exe -NoProfile -STA -File "$wf\screen_control.ps1" -Mode get-path -PathMethod explorer -OutDir $screenDir
```

Window actions include `focus`, `restore`, `minimize`, `maximize`, `locate-buttons`, and `close`. Path methods include `explorer`, `ctrl-l`, `visual`, and `auto`. Opening an HTTP(S) URL via `-Mode open-url -Url ...` is for authorized standalone Windows sessions; use an available first-party browser tool when provided and respect the user's browser preference. Do not use keyboard shortcuts for access-control bypasses.

## Offline image OCR

```powershell
powershell.exe -NoProfile -STA -File "$wf\image_ocr.ps1" -Mode list -Path 'C:\path\to\authorized\images'
powershell.exe -NoProfile -STA -File "$wf\image_ocr.ps1" -Mode ocr -Path 'C:\path\to\authorized\image.png' -Format json -IncludeLines -OutDir $ocrDir
powershell.exe -NoProfile -STA -File "$wf\image_ocr.ps1" -Mode prepare -Path 'C:\path\to\authorized\image.webp' -Scale 2 -Enhance -TileHeight 1600 -OutDir $ocrDir
```

Supported extensions: PNG, JPG, JPEG, WebP, BMP, TIF, TIFF, GIF. OCR formats: `json`, `text`, `markdown`, `csv`. Add `-Recurse` only for a specifically authorized directory tree. Use `-OutFile` to save a user-requested result outside disposable scratch folders. Optional dependency: Python with Pillow (`pip install pillow`) for WebP/GIF conversion, upscaling, enhancement, and tall-image tiling. Check `doctor.ps1` before using OCR.

## Cleanup

Only clean temporary artifacts created for the current task. Cleanup refuses directories outside its designated temporary root (`%TEMP%\webfly3r-screen` or `%TEMP%\webfly3r-ocr`) and does not delete unrelated file types or follow link/junction paths.

```powershell
powershell.exe -NoProfile -STA -File "$wf\screen_control.ps1" -Mode clean -OutDir $screenDir
powershell.exe -NoProfile -STA -File "$wf\image_ocr.ps1" -Mode clean -OutDir $ocrDir
```

If an explicitly requested custom output location is outside the scratch roots, leave it intact.

# Windows CLI reference

Use these examples only when directly authorized to use local Windows scripts and when the environment permits it. Use first-party computer-use or browser tools where provided. Commands assume `$wf` is the directory containing `SKILL.md` and the scripts, not the Antigravity install path.

## Setup

```powershell
powershell.exe -NoProfile -STA -File "$wf\doctor.ps1"
$taskId = [Guid]::NewGuid().ToString('N')
$screenDir = Join-Path (Join-Path $env:TEMP 'codex-webfly3r-screen') $taskId
$ocrDir = Join-Path (Join-Path $env:TEMP 'codex-webfly3r-ocr') $taskId
```

`doctor.ps1` reports compatibility only; an interactive-session flag does not prove desktop access. A local `.env` can be copied from `.env_example`; explicitly supplied flags take precedence. Do not put secrets in it.

## Inspect and locate

```powershell
powershell.exe -NoProfile -STA -File "$wf\screen_control.ps1" -Mode info
powershell.exe -NoProfile -STA -File "$wf\screen_control.ps1" -Mode ui-tree -WindowTitle 'Notepad' -Query 'Save' -OutDir $screenDir
powershell.exe -NoProfile -STA -File "$wf\screen_control.ps1" -Mode find-text -WindowTitle 'Notepad' -Query 'Save' -Exact -MarkMatches -OutDir $screenDir
powershell.exe -NoProfile -STA -File "$wf\screen_control.ps1" -Mode capture -WindowTitle 'Notepad' -Grid -OutDir $screenDir
```

Parse the JSON result. `image`, `annotatedImage`, `cropImage`, `fullImage`, `buttonsImage`, `addressBarImage`, and `diff.diffCropImage` are local file paths; inspect them with the environment's authorized local-image viewer. `matches` returns absolute text coordinates and `bounds` indicates the captured area's origin. Do not mistake window-relative pixels for absolute desktop coordinates.

## Authorized input

Replace the sample coordinates and title with current, observed values. Verify focus and target bounds immediately before acting. Hover and dry-run can still move the cursor. Use `-RestoreClipboard` when pasting and avoid clipboard reads unless needed and authorized.

```powershell
powershell.exe -NoProfile -STA -File "$wf\screen_control.ps1" -Mode hover -X 840 -Y 420 -WindowTitle 'Notepad' -Diff -OutDir $screenDir
powershell.exe -NoProfile -STA -File "$wf\screen_control.ps1" -Mode click -X 840 -Y 420 -WindowTitle 'Notepad' -Diff -OutDir $screenDir
powershell.exe -NoProfile -STA -File "$wf\screen_control.ps1" -Mode drag -X 320 -Y 410 -EndX 980 -EndY 480 -WindowTitle 'Notepad' -OutDir $screenDir
powershell.exe -NoProfile -STA -File "$wf\screen_control.ps1" -Mode scroll -X 960 -Y 540 -Delta -360 -WindowTitle 'Notepad' -Diff -OutDir $screenDir
powershell.exe -NoProfile -STA -File "$wf\screen_control.ps1" -Mode keys -WindowTitle 'Notepad' -PasteText 'Example' -RestoreClipboard -OutDir $screenDir
powershell.exe -NoProfile -STA -File "$wf\screen_control.ps1" -Mode wait -WaitFor text -Query 'Complete' -WindowTitle 'Notepad' -TimeoutSec 15 -OutDir $screenDir
```

Other input flags: `-Double`, `-Triple`, `-Button right`, `-SelectAll`, `-CopyAfter`, `-DryRun`, `-Shortcut`, `-Text`, `-ReadClipboard`, `-NoCapture`, `-RestoreCursor`. Wait supports `change`, `text`, and `text-gone`; check its result rather than just the command's exit status.

## Windows and paths

```powershell
powershell.exe -NoProfile -STA -File "$wf\screen_control.ps1" -Mode window -WindowTitle 'Notepad' -WindowAction locate-buttons -OutDir $screenDir
powershell.exe -NoProfile -STA -File "$wf\screen_control.ps1" -Mode get-path -PathMethod explorer -OutDir $screenDir
```

Window actions include focus, restore, minimize, maximize, locate-buttons, and close. Path methods include explorer, ctrl-l, visual, and auto. Opening an HTTP(S) URL via `-Mode open-url -Url ...` is for authorized standalone Windows sessions; use the available browser tool instead when provided. Respect the user's browser preference. Do not use keyboard shortcuts for access-control bypasses.

## Offline image OCR

```powershell
powershell.exe -NoProfile -STA -File "$wf\image_ocr.ps1" -Mode list -Path 'C:\path\to\authorized\images'
powershell.exe -NoProfile -STA -File "$wf\image_ocr.ps1" -Mode ocr -Path 'C:\path\to\authorized\image.png' -Format json -IncludeLines -OutDir $ocrDir
powershell.exe -NoProfile -STA -File "$wf\image_ocr.ps1" -Mode prepare -Path 'C:\path\to\authorized\image.webp' -Scale 2 -Enhance -TileHeight 1600 -OutDir $ocrDir
```

Supported extensions: PNG, JPG, JPEG, WebP, BMP, TIF, TIFF, GIF. OCR formats: JSON, text, Markdown, CSV. Add `-Recurse` only for a specifically authorized directory tree. Use `-OutFile` to save a user-requested result and do not place it in a disposable scratch folder. Optional dependency: Python with Pillow. Check `doctor.ps1` before using OCR; install dependencies only if permitted.

## Cleanup

Only clean temporary artifacts created for the current task. Cleanup refuses directories outside its designated temporary root and does not delete other file types or follow link/junction paths.

```powershell
powershell.exe -NoProfile -STA -File "$wf\screen_control.ps1" -Mode clean -OutDir $screenDir
powershell.exe -NoProfile -STA -File "$wf\image_ocr.ps1" -Mode clean -OutDir $ocrDir
```

If an explicitly requested custom output location is outside the scratch roots, leave it intact. For cleanup of a specific file elsewhere, verify the exact generated path and user authorization.

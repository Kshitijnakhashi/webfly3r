param(
    [ValidateSet("ocr", "list", "prepare", "clean")]
    [string]$Mode = "ocr",

    [string]$Path = "",
    [switch]$Recurse,

    [ValidateSet("json", "text", "markdown", "csv")]
    [string]$Format = "json",
    [string]$OutFile = "",

    [string]$Language = "en-US",
    [double]$Scale = 1.0,
    [switch]$Enhance,
    [switch]$IncludeLines,

    [int]$TileHeight = 0,
    [int]$TileOverlap = 120,
    [string]$OutDir = ""
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "runtime.ps1")
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch { }

$script:WfEnv = @{}
$script:EnvFilePath = Join-Path (Split-Path -Path $PSScriptRoot -Parent) ".env"
if (Test-Path -LiteralPath $script:EnvFilePath) {
    foreach ($rawLine in (Get-Content -LiteralPath $script:EnvFilePath -ErrorAction SilentlyContinue)) {
        $line = $rawLine.Trim()
        if ([string]::IsNullOrWhiteSpace($line) -or $line.StartsWith("#")) { continue }
        if ($line -match '^([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*)$') {
            $k = $Matches[1].Trim()
            $v = $Matches[2].Trim()
            if (($v.StartsWith('"') -and $v.EndsWith('"') -and $v.Length -ge 2) -or ($v.StartsWith("'") -and $v.EndsWith("'") -and $v.Length -ge 2)) {
                $v = $v.Substring(1, $v.Length - 2)
            }
            $script:WfEnv[$k] = $v
        }
    }
}

if (-not $PSBoundParameters.ContainsKey("Language")) {
    $v = if ($script:WfEnv.ContainsKey("WEBFLY3R_OCR_LANGUAGE") -and -not [string]::IsNullOrWhiteSpace($script:WfEnv["WEBFLY3R_OCR_LANGUAGE"])) { $script:WfEnv["WEBFLY3R_OCR_LANGUAGE"] } else { [Environment]::GetEnvironmentVariable("WEBFLY3R_OCR_LANGUAGE") }
    if (-not [string]::IsNullOrWhiteSpace($v)) { $Language = $v }
}
if (-not $PSBoundParameters.ContainsKey("OutDir")) {
    $v = if ($script:WfEnv.ContainsKey("WEBFLY3R_OCR_OUT_DIR") -and -not [string]::IsNullOrWhiteSpace($script:WfEnv["WEBFLY3R_OCR_OUT_DIR"])) { $script:WfEnv["WEBFLY3R_OCR_OUT_DIR"] } else { [Environment]::GetEnvironmentVariable("WEBFLY3R_OCR_OUT_DIR") }
    if (-not [string]::IsNullOrWhiteSpace($v)) { $OutDir = $v }
}

$SupportedExtensions = @(".png", ".jpg", ".jpeg", ".webp", ".bmp", ".tif", ".tiff", ".gif")
$PillowHelper = Join-Path $PSScriptRoot "pillow_helper.py"

if ([string]::IsNullOrWhiteSpace($OutDir)) {
    $OutDir = Get-WfDefaultOutputDir "ocr"
}

if ($Mode -eq "clean") {
    $removed = Clear-WfGeneratedImages -Path $OutDir -Root (Get-WfDefaultOutputDir "ocr") -Pattern '(_prepared|_tile\d+)\.png$' -AllowRoot
    [PSCustomObject]@{
        mode    = "clean"
        outDir  = $OutDir
        removed = $removed
    } | ConvertTo-Json -Depth 4
    exit 0
}

if ([string]::IsNullOrWhiteSpace($Path)) {
    throw "Parameter -Path is required (path to an image file or folder)."
}

if (-not (Test-Path -LiteralPath $Path)) {
    throw "Path not found: $Path"
}

function Get-TargetImages([string]$targetPath, [bool]$recursive) {
    $item = Get-Item -LiteralPath $targetPath
    if (-not $item.PSIsContainer) {
        $ext = $item.Extension.ToLowerInvariant()
        if ($SupportedExtensions -notcontains $ext) {
            throw "Unsupported image extension '$ext'. Supported: $($SupportedExtensions -join ', ')"
        }
        return @($item)
    }

    $params = @{
        LiteralPath = $item.FullName
        File        = $true
        ErrorAction = "SilentlyContinue"
    }
    if ($recursive) { $params.Recurse = $true }

    $files = Get-ChildItem @params | Where-Object {
        $SupportedExtensions -contains $_.Extension.ToLowerInvariant()
    } | Sort-Object FullName

    return @($files)
}

function Get-ImageMeta([string]$filePath) {
    $python = Get-Command python -ErrorAction SilentlyContinue
    if ($null -ne $python -and (Test-Path -LiteralPath $PillowHelper)) {
        $out = & python $PillowHelper meta $filePath 2>$null
        if ($LASTEXITCODE -eq 0 -and -not [string]::IsNullOrWhiteSpace($out)) {
            return ($out | ConvertFrom-Json)
        }
    }
    return [PSCustomObject]@{ width = $null; height = $null; format = [System.IO.Path]::GetExtension($filePath).TrimStart('.').ToUpperInvariant(); mode = $null }
}

function Invoke-PillowPrepare {
    param(
        [string]$InputPath,
        [string]$OutputDir,
        [double]$ScaleFactor,
        [bool]$DoEnhance,
        [int]$MaxTileHeight,
        [int]$OverlapPx
    )

    $python = Get-Command python -ErrorAction SilentlyContinue
    if ($null -eq $python) {
        throw "Python with Pillow (PIL) is required for WebP conversion, scaling, enhancement, or tiling."
    }

    if (-not (Test-Path $OutputDir)) {
        New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
    }

    $raw = & python $PillowHelper prepare $InputPath $OutputDir ($ScaleFactor.ToString([System.Globalization.CultureInfo]::InvariantCulture)) ($DoEnhance.ToString()) $MaxTileHeight $OverlapPx
    if ($LASTEXITCODE -ne 0) {
        throw "Pillow preprocessing failed for '$InputPath': $raw"
    }
    return @($raw | ConvertFrom-Json)
}

$images = Get-TargetImages -targetPath $Path -recursive:$Recurse.IsPresent

if ($Mode -eq "list") {
    $items = @()
    foreach ($img in $images) {
        $meta = Get-ImageMeta -filePath $img.FullName
        $items += [PSCustomObject]@{
            path      = $img.FullName
            name      = $img.Name
            extension = $img.Extension.ToLowerInvariant()
            bytes     = $img.Length
            width     = $meta.width
            height    = $meta.height
            format    = $meta.format
        }
    }
    [PSCustomObject]@{
        mode   = "list"
        source = (Resolve-Path -LiteralPath $Path).Path
        count  = $items.Count
        images = @($items)
    } | ConvertTo-Json -Depth 5
    exit 0
}

if ($Mode -eq "prepare") {
    $prepared = @()
    foreach ($img in $images) {
        $tiles = Invoke-PillowPrepare `
            -InputPath $img.FullName `
            -OutputDir $OutDir `
            -ScaleFactor $Scale `
            -DoEnhance:$Enhance.IsPresent `
            -MaxTileHeight $TileHeight `
            -OverlapPx $TileOverlap

        $prepared += [PSCustomObject]@{
            source  = $img.FullName
            outputs = @($tiles)
        }
    }
    [PSCustomObject]@{
        mode     = "prepare"
        outDir   = $OutDir
        count    = $prepared.Count
        prepared = @($prepared)
    } | ConvertTo-Json -Depth 6
    exit 0
}

Add-Type -AssemblyName System.Runtime.WindowsRuntime

$null = [Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime]
$null = [Windows.Storage.FileAccessMode, Windows.Storage, ContentType = WindowsRuntime]
$null = [Windows.Storage.Streams.IRandomAccessStream, Windows.Storage.Streams, ContentType = WindowsRuntime]
$null = [Windows.Graphics.Imaging.BitmapDecoder, Windows.Graphics.Imaging, ContentType = WindowsRuntime]
$null = [Windows.Graphics.Imaging.SoftwareBitmap, Windows.Graphics.Imaging, ContentType = WindowsRuntime]
$null = [Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType = WindowsRuntime]
$null = [Windows.Media.Ocr.OcrResult, Windows.Foundation, ContentType = WindowsRuntime]
$null = [Windows.Globalization.Language, Windows.Foundation, ContentType = WindowsRuntime]

$script:AsTaskGeneric = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
    $_.Name -eq 'AsTask' -and
    $_.GetParameters().Count -eq 1 -and
    $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'
})[0]

function Await-WinRT($WinRtTask, [Type]$ResultType) {
    $asTask = $script:AsTaskGeneric.MakeGenericMethod($ResultType)
    $netTask = $asTask.Invoke($null, @($WinRtTask))
    $netTask.Wait(-1) | Out-Null
    return $netTask.Result
}

$ocrEngine = $null
if (-not [string]::IsNullOrWhiteSpace($Language)) {
    $langObj = [Windows.Globalization.Language]::new($Language)
    if ([Windows.Media.Ocr.OcrEngine]::IsLanguageSupported($langObj)) {
        $ocrEngine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage($langObj)
    }
}
if ($null -eq $ocrEngine) {
    $ocrEngine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromUserProfileLanguages()
}
if ($null -eq $ocrEngine) {
    throw "Could not initialize Windows OCR engine. Ensure at least one Windows OCR language pack is installed."
}

function Invoke-WinRtOcrOnFile([string]$filePath) {
    $storageFile = Await-WinRT ([Windows.Storage.StorageFile]::GetFileFromPathAsync($filePath)) ([Windows.Storage.StorageFile])
    $stream = Await-WinRT ($storageFile.OpenAsync([Windows.Storage.FileAccessMode]::Read)) ([Windows.Storage.Streams.IRandomAccessStream])
    try {
        $decoder = Await-WinRT ([Windows.Graphics.Imaging.BitmapDecoder]::CreateAsync($stream)) ([Windows.Graphics.Imaging.BitmapDecoder])
        $bitmap = Await-WinRT ($decoder.GetSoftwareBitmapAsync()) ([Windows.Graphics.Imaging.SoftwareBitmap])
        try {
            $res = Await-WinRT ($ocrEngine.RecognizeAsync($bitmap)) ([Windows.Media.Ocr.OcrResult])
            $lines = @()
            foreach ($ln in $res.Lines) {
                $lines += $ln.Text
            }
            return [PSCustomObject]@{
                text   = ($lines -join "`n")
                lines  = @($lines)
                width  = $bitmap.PixelWidth
                height = $bitmap.PixelHeight
            }
        }
        finally {
            $bitmap.Dispose()
        }
    }
    finally {
        $stream.Dispose()
    }
}

$results = @()
$tempFilesToRemove = @()

try {
    foreach ($img in $images) {
        $ext = $img.Extension.ToLowerInvariant()
        $needsPreprocess = ($ext -eq ".webp") -or ($ext -eq ".gif") -or ($Scale -ne 1.0) -or $Enhance.IsPresent -or ($TileHeight -gt 0)

        $filesToScan = @($img.FullName)
        if ($needsPreprocess) {
            $tmpSubDir = Join-Path $OutDir ("tmp_" + [Guid]::NewGuid().ToString("N"))
            $tempFilesToRemove += $tmpSubDir
            $tiles = Invoke-PillowPrepare `
                -InputPath $img.FullName `
                -OutputDir $tmpSubDir `
                -ScaleFactor $Scale `
                -DoEnhance:$Enhance.IsPresent `
                -MaxTileHeight $TileHeight `
                -OverlapPx $TileOverlap
            $filesToScan = @($tiles | ForEach-Object { $_.path })
        }

        $allLines = @()
        $imgW = $null
        $imgH = $null
        $errMsg = $null

        try {
            foreach ($scanPath in $filesToScan) {
                try {
                    $ocrOut = Invoke-WinRtOcrOnFile -filePath $scanPath
                }
                catch {
                    if (-not $needsPreprocess) {
                        $tmpSubDir = Join-Path $OutDir ("tmp_" + [Guid]::NewGuid().ToString("N"))
                        $tempFilesToRemove += $tmpSubDir
                        $tiles = Invoke-PillowPrepare `
                            -InputPath $scanPath `
                            -OutputDir $tmpSubDir `
                            -ScaleFactor $Scale `
                            -DoEnhance:$Enhance.IsPresent `
                            -MaxTileHeight 0 `
                            -OverlapPx 0
                        $ocrOut = Invoke-WinRtOcrOnFile -filePath $tiles[0].path
                    }
                    else {
                        throw
                    }
                }
                if ($null -eq $imgW) { $imgW = $ocrOut.width; $imgH = $ocrOut.height }
                $allLines += $ocrOut.lines
            }
        }
        catch {
            $errMsg = $_.Exception.Message
        }

        $entry = [ordered]@{
            file   = $img.Name
            path   = $img.FullName
            format = $ext.TrimStart('.')
            width  = $imgW
            height = $imgH
            text   = ($allLines -join "`n")
            error  = $errMsg
        }
        if ($IncludeLines) {
            $entry["lines"] = @($allLines)
        }
        $results += [PSCustomObject]$entry
    }
}
finally {
    foreach ($dir in $tempFilesToRemove) {
        if (Test-Path -LiteralPath $dir -PathType Container) {
            # Only remove generated tiles from the exact per-image folder.
            $null = Clear-WfGeneratedImages -Path $dir -Root $OutDir -Pattern '(_prepared|_tile\d+)\.png$'
            if (@(Get-ChildItem -LiteralPath $dir -Force).Count -eq 0) {
                Remove-Item -LiteralPath $dir -Force -ErrorAction Stop
            }
        }
    }
}

$outputText = ""
switch ($Format) {
    "json" {
        $outputText = ([PSCustomObject]@{
            mode     = "ocr"
            language = $ocrEngine.RecognizerLanguage.LanguageTag
            count    = $results.Count
            results  = @($results)
        } | ConvertTo-Json -Depth 6)
    }
    "text" {
        $chunks = @()
        foreach ($r in $results) {
            $chunks += "=== $($r.file) ==="
            if ($r.error) { $chunks += "[ERROR] $($r.error)" } else { $chunks += $r.text }
            $chunks += ""
        }
        $outputText = ($chunks -join "`n").TrimEnd()
    }
    "markdown" {
        $chunks = @()
        foreach ($r in $results) {
            $chunks += "## $($r.file)"
            $chunks += ""
            if ($r.error) {
                $chunks += "> Error: $($r.error)"
            }
            elseif ([string]::IsNullOrWhiteSpace($r.text)) {
                $chunks += "_(No text detected)_"
            }
            else {
                $chunks += '```text'
                $chunks += $r.text
                $chunks += '```'
            }
            $chunks += ""
        }
        $outputText = ($chunks -join "`n").TrimEnd()
    }
    "csv" {
        $csvRows = $results | Select-Object file, path, format, width, height, text, error | ConvertTo-Csv -NoTypeInformation
        $outputText = ($csvRows -join "`n")
    }
}

if (-not [string]::IsNullOrWhiteSpace($OutFile)) {
    $parent = Split-Path -Path $OutFile -Parent
    if (-not [string]::IsNullOrWhiteSpace($parent) -and -not (Test-Path $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    [System.IO.File]::WriteAllText($OutFile, $outputText, (New-Object System.Text.UTF8Encoding($false)))
    [PSCustomObject]@{
        mode    = "ocr"
        format  = $Format
        count   = $results.Count
        outFile = (Resolve-Path -LiteralPath $OutFile).Path
    } | ConvertTo-Json -Depth 4
}
else {
    Write-Output $outputText
}

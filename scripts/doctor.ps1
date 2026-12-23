# Non-invasive compatibility report. Does not capture the desktop or send input.
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$windows = [Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT
$legacy = Get-Command powershell.exe -ErrorAction SilentlyContinue
$python = Get-Command python -ErrorAction SilentlyContinue
$pillow = $false
if ($python) {
    try {
        & $python.Source -c 'from PIL import Image' 2>$null
        $pillow = $LASTEXITCODE -eq 0
    } catch { }
}
$runtime = [ordered]@{
    windows = $windows
    powershellVersion = $PSVersionTable.PSVersion.ToString()
    windowsPowerShellAvailable = ($null -ne $legacy)
    interactiveSession = [Environment]::UserInteractive
    sessionId = (Get-Process -Id $PID).SessionId
    winrtOcrAvailable = $false
    ocrLanguages = @()
    pythonAvailable = ($null -ne $python)
    pillowAvailable = $pillow
    skillRoot = (Split-Path -Path $PSScriptRoot -Parent)
    scriptsDir = $PSScriptRoot
    envFilePresent = (Test-Path -LiteralPath (Join-Path (Split-Path -Path $PSScriptRoot -Parent) '.env'))
}
if ($windows -and $PSVersionTable.PSEdition -eq 'Desktop') {
    try {
        Add-Type -AssemblyName System.Runtime.WindowsRuntime
        $null = [Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType=WindowsRuntime]
        $runtime.ocrLanguages = @([Windows.Media.Ocr.OcrEngine]::AvailableRecognizerLanguages | ForEach-Object { $_.LanguageTag })
        $runtime.winrtOcrAvailable = $runtime.ocrLanguages.Count -gt 0
    } catch {
        $runtime.ocrError = $_.Exception.Message
    }
}
$runtime | ConvertTo-Json -Depth 4

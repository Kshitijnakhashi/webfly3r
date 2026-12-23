# Shared runtime helpers for the Codex distribution (Windows PowerShell 5.1+).
function Get-WfDefaultOutputDir([string]$Kind) {
    Join-Path ([IO.Path]::GetTempPath()) "codex-webfly3r-$Kind"
}

function Assert-WfChildPath([string]$Path, [string]$Root, [switch]$AllowRoot) {
    $target = [IO.Path]::GetFullPath($Path).TrimEnd([char[]]@('\', '/'))
    $base = [IO.Path]::GetFullPath($Root).TrimEnd([char[]]@('\', '/'))
    $comparison = [StringComparison]::OrdinalIgnoreCase
    if (-not (($AllowRoot -and $target.Equals($base, $comparison)) -or
              $target.StartsWith($base + [IO.Path]::DirectorySeparatorChar, $comparison))) {
        throw "Cleanup refused: '$target' is outside the permitted output directory '$base'."
    }
    # Never follow junctions or symbolic links during cleanup.
    $cursor = $target
    while ($cursor -and $cursor.Length -gt 3) {
        if (Test-Path -LiteralPath $cursor) {
            $item = Get-Item -LiteralPath $cursor -Force -ErrorAction Stop
            if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
                throw "Cleanup refused: reparse point '$cursor'."
            }
        }
        $parent = [IO.Directory]::GetParent($cursor)
        $cursor = if ($null -ne $parent) { $parent.FullName } else { $null }
    }
    return $target
}

function Clear-WfGeneratedImages([string]$Path, [string]$Root, [string]$Pattern, [switch]$AllowRoot) {
    $target = Assert-WfChildPath -Path $Path -Root $Root -AllowRoot:$AllowRoot
    if (-not (Test-Path -LiteralPath $target -PathType Container)) { return 0 }
    $removed = 0
    foreach ($file in (Get-ChildItem -LiteralPath $target -File -Force)) {
        if ($file.Name -match $Pattern -and -not ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            Remove-Item -LiteralPath $file.FullName -Force -ErrorAction Stop
            $removed++
        }
    }
    return $removed
}

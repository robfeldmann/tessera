<#
.SYNOPSIS
Install the host's Windows variant of the pinned libghostty-vt release.

.DESCRIPTION
Windows counterpart of scripts/build-libghostty-vt.sh. Installs the release named in
scripts/ghostty-vt-version.txt under:

  $env:GHOSTTY_VT_OUTPUT_DIR (default: $env:LOCALAPPDATA\tessera\libghostty-vt)
    \<version>\windows-<arch>\

scripts/fetch-libghostty-vt.sh, run in Git for Windows' Bash, downloads and verifies the
release's files. The library is built from the source release with the Zig version that
release asks for, or, with -Prebuilt, taken from Ghostty's own Windows build.

The Ghostty headers are committed under Sources\CGhosttyVT\include\ghostty\. The
script fails when they differ from the release's headers and names the files; for a new
version, pass -UpdateHeaders to copy the release's headers over them.

.PARAMETER Force
Install again even when the variant is already installed.

.PARAMETER UpdateHeaders
Copy the release's headers over the committed ones.

.PARAMETER Prebuilt
Take the library from Ghostty's Windows build instead of building it.

Environment:
  GHOSTTY_VT_OUTPUT_DIR     Output root (default: %LOCALAPPDATA%\tessera\libghostty-vt)
#>

[CmdletBinding()]
param(
    [switch]$Force,
    [switch]$UpdateHeaders,
    [switch]$Prebuilt
)

$ErrorActionPreference = "Stop"

$RepoRoot = Split-Path -Parent $PSScriptRoot
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Write-Step {
    param([string]$Message)
    Write-Host "[build-libghostty-vt] $Message"
}

# ── Version and paths ───────────────────────────────────────────────────────

$versionFile = Join-Path $RepoRoot "scripts\ghostty-vt-version.txt"
$version = (Get-Content -LiteralPath $versionFile | Out-String).Trim()

$arch = switch ($env:PROCESSOR_ARCHITECTURE) {
    "ARM64" { "arm64" }
    "AMD64" { "x86_64" }
    default { throw "unsupported architecture: $env:PROCESSOR_ARCHITECTURE" }
}
$zigArch = switch ($arch) {
    "arm64" { "aarch64" }
    "x86_64" { "x86_64" }
}
$variant = "windows-$arch"

$outputRoot = if ($env:GHOSTTY_VT_OUTPUT_DIR) {
    $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($env:GHOSTTY_VT_OUTPUT_DIR)
} else {
    Join-Path $env:LOCALAPPDATA "tessera\libghostty-vt"
}
$installDir = Join-Path $outputRoot "$version\$variant"
$metadataFile = Join-Path $installDir "build-metadata.txt"
$work = Join-Path $outputRoot "build\$version\$variant"

# A baseline CPU keeps the library portable; Zig otherwise uses the build machine's.
$zigFlags = @("-Dcpu=baseline", "-Dsimd=false", "-Doptimize=ReleaseFast")
$recipe = if ($Prebuilt) { "prebuilt" } else { "zig build $($zigFlags -join ' ')" }

function Test-CommittedHeaders {
    $committed = Join-Path $RepoRoot "Sources\CGhosttyVT\include\ghostty"
    $released = Join-Path $installDir "include\ghostty"
    if ($UpdateHeaders) {
        if (Test-Path -LiteralPath $committed) {
            Remove-Item -LiteralPath $committed -Recurse -Force
        }
        Copy-Item -LiteralPath $released -Destination $committed -Recurse
        Write-Step "updated the committed Ghostty headers: $committed"
        return
    }
    # Compare text with line endings normalized: Git may check either tree out with CRLF.
    # -LiteralPath throughout: a checkout path may contain [ or ], which -Path reads as
    # wildcards.
    $relative = {
        param([string]$Root)
        $base = (Resolve-Path -LiteralPath $Root).Path.TrimEnd('\')
        Get-ChildItem -LiteralPath $base -Recurse -File |
            ForEach-Object { $_.FullName.Substring($base.Length + 1) }
    }
    if (-not (Test-Path -LiteralPath $committed)) {
        throw "the committed Ghostty headers are missing: $committed"
    }
    # Absolute paths: the .NET file reads below ignore PowerShell's location.
    $released = (Resolve-Path -LiteralPath $released).Path
    $committed = (Resolve-Path -LiteralPath $committed).Path
    $names = @(& $relative $released) + @(& $relative $committed) | Sort-Object -Unique
    $differences = foreach ($name in $names) {
        $left = Join-Path $released $name
        $right = Join-Path $committed $name
        if (-not (Test-Path -LiteralPath $left)) {
            "only committed: $name"
        } elseif (-not (Test-Path -LiteralPath $right)) {
            "missing from the commit: $name"
        } elseif (([System.IO.File]::ReadAllText($left) -replace "`r`n", "`n") -cne
            ([System.IO.File]::ReadAllText($right) -replace "`r`n", "`n")) {
            "differs: $name"
        }
    }
    if ($differences) {
        $differences | ForEach-Object { Write-Host "  $_" }
        throw ("the committed Ghostty headers differ from those of libghostty-vt $version; " +
            "copy the release's with scripts\build-libghostty-vt.ps1 -UpdateHeaders")
    }
}

# ── Early exit when already installed ───────────────────────────────────────

if (-not $Force -and (Test-Path -LiteralPath $metadataFile) -and
    ((Get-Content -LiteralPath $metadataFile) -contains "recipe=$recipe")) {
    Test-CommittedHeaders
    Write-Step "libghostty-vt already installed: $installDir"
    exit 0
}

# ── Release files ───────────────────────────────────────────────────────────

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    throw "Git for Windows is required"
}
# By path: the bash on PATH may be WSL's. git --exec-path is <root>\<toolchain>\libexec\git-core.
$bash = Join-Path (git --exec-path) "..\..\..\bin\bash.exe"
if (-not (Test-Path -LiteralPath $bash)) {
    throw "Git for Windows has no Bash at $bash"
}

# Download and verify one file of the release; returns its path.
function Get-ReleaseFile {
    param([string]$Name)
    $script = (Join-Path $PSScriptRoot "fetch-libghostty-vt.sh") -replace '\\', '/'
    $callerRoot = $env:GHOSTTY_VT_OUTPUT_DIR
    $env:GHOSTTY_VT_OUTPUT_DIR = $outputRoot
    try {
        $path = & $bash $script $Name
    } finally {
        $env:GHOSTTY_VT_OUTPUT_DIR = $callerRoot
    }
    if ($LASTEXITCODE -ne 0) {
        throw "fetching $Name failed"
    }
    return $path
}

# Unpack an archive without its top-level directory. Windows' own tar reads zip files too;
# the tar on PATH may be Git's, which does not and takes C: for a host.
function Expand-Release {
    param([string]$Archive, [string]$Destination)
    New-Item -ItemType Directory -Force -Path $Destination | Out-Null
    & "$env:SystemRoot\System32\tar.exe" -xf $Archive -C $Destination --strip-components 1
    if ($LASTEXITCODE -ne 0) {
        throw "unpacking $Archive failed"
    }
}

# ── Zig ─────────────────────────────────────────────────────────────────────

# SHA-256 of ziglang.org's Windows archives, from https://ziglang.org/download/index.json.
$ZigChecksums = @{
    "zig-aarch64-windows-0.17.0" = "0a59d91fa1cb40cf068e9b0954434ce973500c7a2ea749f1e01af62cdab52d26"
    "zig-x86_64-windows-0.17.0" = "b5663f69581dcf391293fbf16c06cb80d81d806545ce618b4d0bab7f0eb8c428"
}

function Resolve-Zig {
    param([string]$ZigVersion)
    $onPath = Get-Command zig -ErrorAction SilentlyContinue
    if ($onPath -and ((& $onPath.Source version) -eq $ZigVersion)) {
        return $onPath.Source
    }
    $zigName = "zig-$zigArch-windows-$ZigVersion"
    $zigRoot = Join-Path $env:LOCALAPPDATA "Programs\zig"
    $zigExe = Join-Path $zigRoot "$zigName\zig.exe"
    if (Test-Path $zigExe) {
        return $zigExe
    }
    $checksum = $ZigChecksums[$zigName]
    if (-not $checksum) {
        throw "no checksum is pinned for $zigName; add it to `$ZigChecksums"
    }
    Write-Step "installing Zig $ZigVersion to $zigRoot"
    New-Item -ItemType Directory -Force -Path $zigRoot | Out-Null
    $zipPath = Join-Path $env:TEMP "$zigName.zip"
    & curl.exe -fL --retry 3 -o $zipPath "https://ziglang.org/download/$ZigVersion/$zigName.zip"
    if ($LASTEXITCODE -ne 0) {
        throw "failed to download Zig $ZigVersion"
    }
    if ((Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash -ne $checksum) {
        Remove-Item -LiteralPath $zipPath
        throw "refusing $zigName.zip: its checksum is not the pinned one"
    }
    Expand-Archive -Path $zipPath -DestinationPath $zigRoot -Force
    Remove-Item $zipPath
    if (-not (Test-Path $zigExe)) {
        throw "Zig archive did not produce $zigExe"
    }
    return $zigExe
}

# ── Install ─────────────────────────────────────────────────────────────────

foreach ($directory in @($work, $installDir)) {
    if (Test-Path -LiteralPath $directory) {
        Remove-Item -LiteralPath $directory -Recurse -Force
    }
}

if ($Prebuilt) {
    Expand-Release (Get-ReleaseFile $variant) $installDir
} else {
    $source = Join-Path $work "source"
    $deps = Join-Path $work "deps"
    Expand-Release (Get-ReleaseFile "source") $source
    Expand-Release (Get-ReleaseFile "deps") $deps

    $manifest = Get-Content -LiteralPath (Join-Path $source "build.zig.zon") -Raw
    if ($manifest -notmatch '\.minimum_zig_version\s*=\s*"([^"]+)"') {
        throw "build.zig.zon names no minimum_zig_version"
    }
    $zig = Resolve-Zig $Matches[1]

    # With --system, Zig takes every package from that directory and fetches nothing.
    # Ghostty asks for an empty global cache beside it.
    Write-Step "$recipe ($zig)"
    $callerCache = $env:ZIG_GLOBAL_CACHE_DIR
    $env:ZIG_GLOBAL_CACHE_DIR = Join-Path $work "zig-cache"
    Push-Location -LiteralPath $source
    try {
        & $zig build --system $deps --prefix $installDir @zigFlags
        if ($LASTEXITCODE -ne 0) {
            throw "zig build failed with exit code $LASTEXITCODE"
        }
    } finally {
        Pop-Location
        $env:ZIG_GLOBAL_CACHE_DIR = $callerCache
    }
    Copy-Item -LiteralPath (Join-Path $source "LICENSE") -Destination $installDir
    Remove-Item -LiteralPath $work -Recurse -Force
}

foreach ($file in @("include\ghostty\vt.h", "lib\ghostty-vt-static.lib", "LICENSE")) {
    if (-not (Test-Path -LiteralPath (Join-Path $installDir $file))) {
        throw "the install is missing $file"
    }
}

# Written last: it marks the install as complete.
$metadata = @("version=$version", "variant=$variant", "recipe=$recipe") -join "`n"
[System.IO.File]::WriteAllText($metadataFile, $metadata + "`n", $Utf8NoBom)

Test-CommittedHeaders
Write-Step "Installed libghostty-vt: $installDir"

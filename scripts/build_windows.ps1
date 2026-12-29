#requires -Version 5.1
<#
.SYNOPSIS
  Builds the Windows release of ykn_music_pet, even when the project lives in
  a directory whose path contains non-ASCII (e.g. Chinese) characters.

.DESCRIPTION
  Flutter's Windows build calls gen_snapshot.exe, which cannot read the AOT
  snapshot input when the project path is not ASCII. This script creates an
  ASCII-only NTFS junction next to the project directory, runs
  "flutter build windows --release" through that junction, and removes the
  junction afterwards (unless -KeepLink is given).

  The build output still lands in the real project directory:
    <project>\build\windows\x64\runner\Release\ykn_music_pet.exe

.PARAMETER KeepLink
  Keep the ASCII junction after the build (useful before running
  "flutter run -d windows" or debugging from an IDE through that path).

.PARAMETER Debug
  Build the debug configuration instead of release.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File scripts\build_windows.ps1
#>
param(
  [switch]$KeepLink,
  [switch]$Debug
)

$ErrorActionPreference = 'Stop'

$projectDir = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$config = if ($Debug) { 'debug' } else { 'release' }

function Test-AsciiPath([string]$Value) {
  foreach ($ch in $Value.ToCharArray()) {
    if ([int]$ch -gt 127) { return $false }
  }
  return $true
}

$linkDir = $null
$createdLink = $false

try {
  if (Test-AsciiPath $projectDir) {
    $buildDir = $projectDir
  } else {
    $parent = Split-Path -Path $projectDir -Parent
    $linkDir = Join-Path $parent 'ykn_pet_build'
    if (-not (Test-AsciiPath $linkDir)) {
      $linkDir = Join-Path $env:PUBLIC 'ykn_pet_build'
      Write-Host "Parent directory is not ASCII either; using $linkDir"
    }

    if (Test-Path -LiteralPath $linkDir) {
      $item = Get-Item -LiteralPath $linkDir -Force
      $isLink = ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0
      $target = $null
      if ($isLink) {
        $target = @($item.Target)[0]
        if ($target) { $target = ([string]$target).TrimEnd('\') }
      }
      $expected = $projectDir.TrimEnd('\')
      if (-not $isLink -or ($target -and ($target -ine $expected))) {
        throw "Path '$linkDir' already exists and is not a junction to '$projectDir'. Remove it or choose another location."
      }
      # Reuse our junction. Compare via resolved paths in case ShortName differs.
      if (-not $target) {
        $resolved = (Resolve-Path -LiteralPath $linkDir).Path.TrimEnd('\')
        if ($resolved -ine $expected) {
          throw "Path '$linkDir' exists and does not resolve to '$projectDir'."
        }
      }
    } else {
      $null = & cmd.exe /d /c "mklink /J `"$linkDir`" `"$projectDir`""
      if ($LASTEXITCODE -ne 0) {
        throw "Failed to create junction '$linkDir' -> '$projectDir'."
      }
      $createdLink = $true
    }
    $buildDir = $linkDir
  }

  Write-Host "Building $config through: $buildDir"
  & cmd.exe /d /c "cd /d `"$buildDir`" && flutter build windows --$config"
  $code = $LASTEXITCODE
  if ($code -ne 0) {
    throw "flutter build windows --$config failed with exit code $code"
  }

  $exe = Join-Path $projectDir "build\windows\x64\runner\$((Get-Culture).TextInfo.ToTitleCase($config))\ykn_music_pet.exe"
  if (Test-Path -LiteralPath $exe) {
    Write-Host "Output: $exe"
  }
} finally {
  if ($createdLink -and $linkDir -and (Test-Path -LiteralPath $linkDir) -and -not $KeepLink) {
    # rmdir on a junction removes only the link, never the target contents.
    & cmd.exe /d /c "rmdir `"$linkDir`""
  }
}

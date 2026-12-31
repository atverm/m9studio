# install.ps1 installs M9 Studio on Windows from a release, with the
# release's own installer (examples/Setup, docs/installer-plan.md), as
# install.sh does on Linux and macOS.  In PowerShell:
#
#   irm https://raw.githubusercontent.com/atverm/m9studio/main/install.ps1 | iex
#
# or, with options, save it and run
#
#   powershell -ExecutionPolicy Bypass -File install.ps1 [options]
#
# It says each step before it takes it:
#   1. Git for Windows: the IDE builds programs with its sh.  When there is
#      none it offers to install it with winget (asked first), else says
#      where to get it and stops.
#   2. m9: the m9c.exe -M9C names, else $env:M9C, else m9c on PATH, at
#      least $M9cNeeds, with its library and the gcc of m9's Windows package
#      beside it.  When there is none, -M9Zip names m9's Windows zip (a
#      file or an address; else the latest release of m9c's), which is
#      unpacked into M9HOME\m9 (-M9Home; %LOCALAPPDATA%\M9Studio) and
#      installed there by its install.bat (asked first): it does not add the extension, PATH or the
#      tutorial.  The zip is held to the sha256 of the .receipt beside it.
#   3. the release's SHA256SUMS, and its installer for Windows
#      (m9studio-setup-windows-x86_64-VERSION.exe), held to the SHA-256
#      SHA256SUMS states: one that differs is refused, and nothing is
#      installed.  Its SetupCmd, with the options given and that m9c,
#      installs the ready-built Studio (held to its SHA-256 too) in
#      %LOCALAPPDATA%\Programs\M9Studio, the data folder
#      %LOCALAPPDATA%\M9Studio, the examples in Documents\M9Studio, the
#      shortcuts on the desktop and in the Start menu, the command m9ide.cmd
#      in INSTALL\bin, on your user PATH, and the uninstaller in Apps.  Its
#      lines begin "setup: ".
#
# Options: -From DIR-OR-ADDRESS (the release's files; else the latest
# release on GitHub; $env:M9STUDIO_FROM too), -M9C PATH, -M9Zip
# FILE-OR-ADDRESS, -M9Home DIR, -Yes, -Force (an m9 package that is there already is
# moved aside, never deleted), and for the installer -Install DIR, -Data
# DIR, -Projects DIR, -Bin DIR, -Desktop DIR, -NoDesktop, -NoMenu, -NoPath,
# -Designer (not on Windows yet: it says so).
param(
  [string]$From = $(if ($env:M9STUDIO_FROM) { $env:M9STUDIO_FROM } else { 'https://github.com/atverm/m9studio/releases/latest/download' }),
  [string]$M9C = $env:M9C,
  [string]$M9Zip = '',
  [string]$M9Home = (Join-Path $env:LOCALAPPDATA 'M9Studio'),
  [string]$Install = '', [string]$Data = '', [string]$Projects = '', [string]$Bin = '', [string]$Desktop = '',
  [switch]$Yes, [switch]$Force, [switch]$NoPath, [switch]$NoMenu, [switch]$NoDesktop, [switch]$Designer
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'          # Invoke-WebRequest is slow with its bar
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
$M9cNeeds = [version]'0.34.0'      # Sqlite, PlotSpec's error bars and fonts, and the gcc pieces a window needs

function Say($s) { Write-Host "install: $s" }
function Die($s) { Write-Host "install: $s" -ForegroundColor Red; exit 1 }
function Step($s) { Write-Host ''; Write-Host "install: -- $s" }
function Asked($q) {
  if ($Yes) { return $true }
  try { $a = Read-Host "install: $q [y/N]" } catch { return $false }
  return $a -match '^(y|yes)$'
}
function Unix($p) {              # C:\a\b -> /c/a/b, for Git's sh
  $p = $p -replace '\\', '/'
  if ($p -match '^([A-Za-z]):(.*)$') { return '/' + $Matches[1].ToLower() + $Matches[2] }
  return $p
}
function Fetch($from, $name, $to) {
  if ($from -match '^https?://') {
    try { Invoke-WebRequest -UseBasicParsing -Uri "$from/$name" -OutFile $to }
    catch { Die "$name cannot be fetched from ${from}: $($_.Exception.Message)" }
  } else {
    $f = Join-Path $from $name
    if (-not (Test-Path $f)) { Die "$name is not in $from" }
    Copy-Item $f $to
  }
}
function Untar($archive, $into) {
  & "$env:SystemRoot\System32\tar.exe" -xf $archive -C $into
  if ($LASTEXITCODE -ne 0) { Die "$archive could not be unpacked" }
}

if ($env:OS -ne 'Windows_NT') { Die 'this script is for Windows; on Linux and macOS, install.sh' }
if (-not [Environment]::Is64BitOperatingSystem) { Die 'M9 Studio for Windows is 64-bit' }
# where m9's Windows package goes when this script installs it, as before
New-Item -ItemType Directory -Force $M9Home | Out-Null
$M9Home = (Resolve-Path $M9Home).Path

# ---- 1. Git for Windows
Step '1. Git for Windows, for its sh'
function FindBash {
  $c = @("$env:ProgramFiles\Git\bin\bash.exe", "$env:LOCALAPPDATA\Programs\Git\bin\bash.exe")
  $g = Get-Command git.exe -ErrorAction SilentlyContinue
  if ($g) { $c += (Join-Path (Split-Path (Split-Path $g.Source)) 'bin\bash.exe') }
  foreach ($b in $c) { if (Test-Path $b) { return $b } }
  return $null
}
$Bash = FindBash
if (-not $Bash) {
  Say 'there is no Git for Windows: the IDE builds programs with its sh'
  if ((Get-Command winget.exe -ErrorAction SilentlyContinue) -and (Asked 'install Git for Windows with winget?')) {
    & winget.exe install --id Git.Git -e --source winget --silent --accept-package-agreements --accept-source-agreements
    $Bash = FindBash
  }
  if (-not $Bash) { Die 'install Git for Windows (https://git-scm.com/download/win), then run this again' }
}
Say $Bash

# ---- 2. m9
Step "2. m9c, at least $M9cNeeds, with m9's gcc"
function Version($exe) {
  try { $v = & $exe --version 2>$null | Select-Object -First 1 } catch { return $null }
  if ($v -match '^m9c (\d+\.\d+\.\d+)') { return [version]$Matches[1] }
  return $null
}
if (-not $M9C) {
  $g = Get-Command m9c.exe -ErrorAction SilentlyContinue
  if ($g) { $M9C = $g.Source }
}
if ((-not $M9C) -or -not (Test-Path $M9C)) {
  if (-not $M9Zip) {
    try {
      $rel = Invoke-RestMethod -UseBasicParsing 'https://api.github.com/repos/atverm/m9c/releases/latest'
      $asset = $rel.assets | Where-Object { $_.name -like 'm9-*-windows-x86_64.zip' } | Select-Object -First 1
      if ($asset) { $M9Zip = $asset.browser_download_url }
    } catch { }
  }
  if (-not $M9Zip) { Die "there is no m9c: -M9C names none, and none is on PATH.  Name m9's Windows zip with -M9Zip, or install m9 first" }
  Say "there is no m9c; m9's Windows package: $M9Zip"
  if (-not (Asked "unpack it into $M9Home\m9 and install it there?")) { Die 'then install m9 first, or name its m9c.exe with -M9C' }
  $name = Split-Path -Leaf ($M9Zip -replace '[?#].*$', '')
  $m9dir = Join-Path $M9Home 'm9'
  New-Item -ItemType Directory -Force $m9dir | Out-Null
  $zip = Join-Path $m9dir $name
  $receipt = "$zip.receipt"
  if ($M9Zip -match '^https?://') {
    try { Invoke-WebRequest -UseBasicParsing -Uri $M9Zip -OutFile $zip } catch { Die "$M9Zip cannot be fetched: $($_.Exception.Message)" }
    try { Invoke-WebRequest -UseBasicParsing -Uri "$M9Zip.receipt" -OutFile $receipt } catch { }
  } else {
    if (-not (Test-Path $M9Zip)) { Die "$M9Zip is not there" }
    if ((Resolve-Path $M9Zip).Path -ne $zip) {
      Copy-Item $M9Zip $zip
      if (Test-Path "$M9Zip.receipt") { Copy-Item "$M9Zip.receipt" $receipt }
    }
  }
  # its receipt states its sha256: one that differs is refused
  if (Test-Path $receipt) {
    $m = Select-String -Path $receipt -Pattern '^sha256:\s*([0-9a-fA-F]{64})' | Select-Object -First 1
    if (-not $m) { Die "$receipt states no sha256" }
    $want = $m.Matches[0].Groups[1].Value.ToLower()
    if ((Get-FileHash -Algorithm SHA256 $zip).Hash.ToLower() -ne $want) { Die "$name is not what its receipt states: refused, and m9 was not installed" }
    Say "${name}: SHA-256 as its receipt states"
  } elseif ($M9Zip -match '^https?://') { Die "$name has no receipt beside it: refused" }
  else { Say "${name}: no receipt beside it, so its SHA-256 is not checked" }
  $top = Join-Path $m9dir ($name -replace '\.zip$', '')
  if (Test-Path $top) {
    if (-not $Force) { Die "$top is there already: -Force moves it aside and installs again, or name its m9c.exe with -M9C" }
    $n = 1; while (Test-Path "$top.old$n") { $n++ }
    Move-Item $top "$top.old$n"; Say "the one that was there is now $top.old$n"
  }
  Untar $zip $m9dir
  if (-not (Test-Path "$top\install.bat")) { Die "$name holds no m9 for Windows (no install.bat in $top)" }
  Say "m9's install.bat, in $top (its own log: $top\install-studio.log)"
  # three answers for m9setup: no VS Code extension, no PATH, no tutorial
  Push-Location $top
  "n`nn`nn`n" | & cmd.exe /c 'install.bat -y' > (Join-Path $top 'install-studio.log') 2>&1
  $rc = $LASTEXITCODE
  Pop-Location
  if ($rc -ne 0) { Die "m9 did not install: $top\install-studio.log" }
  $M9C = Join-Path $top 'bin\m9c.exe'
}
if (-not (Test-Path $M9C)) { Die "$M9C is not there" }
$M9C = (Resolve-Path $M9C).Path
$has = Version $M9C
if (-not $has) { Die "$M9C does not say its version" }
if ($has -lt $M9cNeeds) { Die "$M9C is m9c $has; the Studio needs $M9cNeeds or later" }
$m9top = Split-Path (Split-Path $M9C)
$lib = $null
if ($env:M9LIBRARY) { $lib = ($env:M9LIBRARY -split ';')[0] }
if (-not $lib) { foreach ($d in @("$m9top\lib\m9", "$m9top\corpus")) { if (Test-Path "$d\Io.m9") { $lib = $d; break } } }
if (-not $lib) { Die "m9c's library is not beside ${M9C}: name it, `$env:M9LIBRARY" }
foreach ($m in 'Sqlite', 'HttpServer', 'Tcp', 'Json', 'Png', 'PlotSpec') {
  if (-not (Test-Path "$lib\$m.m9")) { Die "m9c $has has no module $m in its library ($lib): the Studio needs an m9c that has (0.34 or later)" }
}
if (-not (Test-Path "$m9top\ucrt64\bin\gcc.exe")) { Die "there is no gcc beside $M9C ($m9top\ucrt64\bin): the Studio builds with the gcc of m9's Windows package" }
# a window needs these of m9's gcc; a 0.33.0-dev package came without them
foreach ($f in 'lib\libgdi32.a', 'lib\libcomdlg32.a', 'lib\libpsapi.a', 'lib\libpthread.a', 'include\assert.h') {
  if (-not (Test-Path "$m9top\ucrt64\$f")) { Die "m9's gcc in $m9top\ucrt64 has no ${f}: the Studio needs m9 0.34.0's Windows package or later" }
}
Say "$M9C, m9c $has, its library in $lib"

# ---- 3. the installer
Step "3. the release's installer, from $From"
$T = Join-Path ([IO.Path]::GetTempPath()) ("m9studio-" + [guid]::NewGuid().ToString('N').Substring(0, 12))
New-Item -ItemType Directory $T | Out-Null
Fetch $From 'SHA256SUMS' "$T\SHA256SUMS"
$name = $null; $want = $null
foreach ($line in Get-Content "$T\SHA256SUMS") {
  if ($line -match '^([0-9a-fA-F]{64}) [ *]?(m9studio-setup-windows-x86_64-.+\.exe)$') { $want = $Matches[1].ToLower(); $name = $Matches[2]; break }
}
if (-not $name) { Die 'the release has no installer for Windows' }
Fetch $From $name "$T\$name"
if ((Get-FileHash -Algorithm SHA256 "$T\$name").Hash.ToLower() -ne $want) { Die "$name is not what SHA256SUMS states: refused, nothing is installed" }
Say "${name}: SHA-256 as stated"
# the installer unpacks itself (examples/Setup/Unwrap.m9) and is run without its window
& "$T\$name" --extract "$T\x" | Out-Host
if ($LASTEXITCODE -ne 0) { Die "$name could not be unpacked" }
# --extract puts the installer's files in the folder named
$S = Get-Item "$T\x"
if (-not (Test-Path (Join-Path $S.FullName 'SetupCmd.exe'))) { Die "$name has no SetupCmd.exe" }
$a = @('--from', $From, '--m9c', $M9C)
if ($Install) { $a += @('--install', $Install) }
if ($Data) { $a += @('--data', $Data) }
if ($Projects) { $a += @('--projects', $Projects) }
if ($Bin) { $a += @('--bin', $Bin) }
if ($Desktop) { $a += @('--desktop', $Desktop) }
if ($NoDesktop) { $a += '--no-desktop' }
if ($NoMenu) { $a += '--no-menu' }
if ($NoPath) { $a += '--no-path' }
if ($Designer) { $a += '--designer' }
& (Join-Path $S.FullName 'SetupCmd.exe') @a | Out-Host
if ($LASTEXITCODE -ne 0) { Die 'the installer stopped (its last line says why)' }
Remove-Item -Recurse -Force $T -ErrorAction SilentlyContinue

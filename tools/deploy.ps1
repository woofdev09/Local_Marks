# Copies the dev version of Local Marks into the game's Addon folder for testing.
# Your settings and drawn marks (.data) are never touched.
#
#   powershell -ExecutionPolicy Bypass -File tools\deploy.ps1
#   powershell -ExecutionPolicy Bypass -File tools\deploy.ps1 -Dest "D:\Other\Documents\Addon\Local_Marks"
param(
  [string]$Dest = 'C:\AAClassic\Documents\Addon\Local_Marks',
  [switch]$Force   # copy even if the checks below fail
)
$ErrorActionPreference = 'Stop'
$src = Split-Path -Parent $PSScriptRoot

$addonDir = Split-Path -Parent $Dest
if (-not (Test-Path $addonDir)) { throw "Addon folder not found: $addonDir (pass -Dest)" }

# ---- checks for things the game's Lua rejects (no Lua on this PC to test with) ----
$main = Join-Path $src 'main.lua'
$problems = @()
$locals = 0
$depth = 0   # rough block depth, so only main-chunk locals are counted
foreach ($line in Get-Content $main) {
  $code = ($line -replace '--.*$', '')
  if ($depth -eq 0) {
    if ($code -match '^local function \w+') { $locals++ }
    elseif ($code -match '^local ([\w\s,]+?)(=|$)') { $locals += ($Matches[1].Split(',') | Where-Object { $_.Trim() }).Count }
  }
  $code = $code -replace '"([^"\\]|\\.)*"', '""' -replace "'([^'\\]|\\.)*'", "''"
  $opens = ([regex]::Matches($code, '\b(function|do|then|repeat)\b')).Count
  $opens -= ([regex]::Matches($code, '\belseif\b')).Count   # elseif ... then reuses the if's end
  $closes = ([regex]::Matches($code, '\b(end|until)\b')).Count
  $depth += $opens - $closes
  if ($depth -lt 0) { $depth = 0 }
}
Write-Host ("main.lua: about {0} top-level locals (the game's limit is 200)" -f $locals)
if ($locals -gt 200) { $problems += "more than 200 top-level locals: move new constants into a table" }
elseif ($locals -gt 190) { Write-Warning "close to the 200-local limit" }
if (Select-String -Path $main -Pattern '(?<![\w.:])next\s*\(' -Quiet) {
  $problems += "calls global next(), which the game's Lua doesn't have: use pairs()"
}
if ($problems.Count -gt 0) {
  $problems | ForEach-Object { Write-Warning $_ }
  if (-not $Force) { throw "Not copied. Fix the above or pass -Force." }
}

# ---- copy everything except dot-folders (.data, .git) and tools ----
New-Item -ItemType Directory -Force $Dest | Out-Null
$items = Get-ChildItem -Path $src -Force | Where-Object { $_.Name -notlike '.*' -and $_.Name -ne 'tools' }
foreach ($it in $items) {
  Copy-Item -Path $it.FullName -Destination $Dest -Recurse -Force
  Write-Host "  copied $($it.Name)"
}

# A fresh folder needs .data\settings.txt (File:Write can't create folders). Never overwrite it.
$data = Join-Path $Dest '.data'
if (-not (Test-Path (Join-Path $data 'settings.txt'))) {
  New-Item -ItemType Directory -Force $data | Out-Null
  New-Item -ItemType File (Join-Path $data 'settings.txt') | Out-Null
  Write-Host "  created empty .data\settings.txt"
}

$ver = (Select-String -Path $main -Pattern 'version\s*=\s*"([^"]+)"' | Select-Object -First 1).Matches[0].Groups[1].Value
Write-Host "Local Marks $ver copied to $Dest"
Write-Host "In game: log out to character select and back in to load it."

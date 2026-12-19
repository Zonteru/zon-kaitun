# run.ps1 - run zon_kaitun.lua against the mock executor and assert behaviour.
#   .\run.ps1
# exit code 0 = all checks passed.

$ErrorActionPreference = "Stop"
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$root = Split-Path -Parent $here
$script = Join-Path $root "zon_kaitun.lua"

$tools = Join-Path $env:TEMP "luau-cli"
$exe = Join-Path $tools "luau.exe"
if (-not (Test-Path $exe)) {
    New-Item -ItemType Directory -Force -Path $tools | Out-Null
    $zip = Join-Path $tools "luau.zip"
    Write-Host "[*] fetching luau CLI"
    Invoke-WebRequest -Uri "https://github.com/luau-lang/luau/releases/latest/download/luau-windows.zip" -OutFile $zip -UseBasicParsing
    Expand-Archive -Path $zip -DestinationPath $tools -Force
}

$mock = Get-Content (Join-Path $here "mock.lua") -Raw
$drive = Get-Content (Join-Path $here "drive.lua") -Raw
$hub = Get-Content $script -Raw

# embed the hub source as a Lua long string so drive.lua can run it once per scenario
$eq = "===="
while ($hub.Contains("]" + $eq + "]")) { $eq = $eq + "=" }
$all = $mock + "`n`n" + "ZON_SRC = [" + $eq + "[`n" + $hub + "`n]" + $eq + "]`n`n" + $drive + "`n"

$allPath = Join-Path $env:TEMP "zon_kaitun_all.lua"
[System.IO.File]::WriteAllText($allPath, $all, (New-Object System.Text.UTF8Encoding($false)))

& $exe $allPath
exit $LASTEXITCODE

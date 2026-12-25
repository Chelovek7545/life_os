param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^\d+\.\d+\.\d+$')]
    [string]$Version,
    [string]$BuildDirectory = 'build/windows/x64/runner/Release',
    [string]$OutputDirectory = 'dist'
)

$ErrorActionPreference = 'Stop'
$buildPath = (Resolve-Path -LiteralPath $BuildDirectory).Path
foreach ($required in @('Pulse.exe', 'flutter_windows.dll', 'data')) {
    if (-not (Test-Path -LiteralPath (Join-Path $buildPath $required))) {
        throw "Missing Windows build file: $required"
    }
}

$stagingRoot = if ($env:RUNNER_TEMP) { $env:RUNNER_TEMP } else { [IO.Path]::GetTempPath() }
$stagingPath = Join-Path $stagingRoot ('pulse-windows-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $stagingPath | Out-Null
Get-ChildItem -LiteralPath $buildPath -Force |
    Where-Object { $_.Name -notlike '*.pdb' -and $_.Name -notlike 'Pulse.previous-*.exe' } |
    Copy-Item -Destination $stagingPath -Recurse

$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/vswhere.exe'
$visualStudio = & $vswhere -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if ($LASTEXITCODE -ne 0 -or -not $visualStudio) {
    throw 'Visual Studio C++ tools were not found.'
}
$redist = Join-Path $visualStudio 'VC/Redist/MSVC'
$runtime = Get-ChildItem -LiteralPath $redist -Directory |
    Sort-Object LastWriteTime -Descending |
    ForEach-Object {
        $x64 = Join-Path $_.FullName 'x64'
        if (Test-Path -LiteralPath $x64) {
            Get-ChildItem -LiteralPath $x64 -Directory -Filter 'Microsoft.VC*.CRT'
        }
    } | Select-Object -First 1
if (-not $runtime) { throw 'The redistributable x64 Visual C++ runtime was not found.' }
Get-ChildItem -LiteralPath $runtime.FullName -File -Filter '*.dll' |
    Copy-Item -Destination $stagingPath
foreach ($dll in @('msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll')) {
    if (-not (Test-Path -LiteralPath (Join-Path $stagingPath $dll))) {
        throw "Missing Visual C++ runtime: $dll"
    }
}

$outputPath = (New-Item -ItemType Directory -Force -Path $OutputDirectory).FullName
$archive = Join-Path $outputPath "Pulse-$Version-windows-x64.zip"
Compress-Archive -Path (Join-Path $stagingPath '*') -DestinationPath $archive -Force
Write-Output "Packaged Windows application: $archive"

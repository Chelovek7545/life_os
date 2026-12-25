param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^\d+\.\d+\.\d+$')]
    [string]$Version,
    [Parameter(Mandatory = $true)]
    [ValidateRange(0, 65535)]
    [int]$BuildNumber,
    [string]$ArchivePath = "dist/Pulse-$Version-windows-x64.zip",
    [string]$OutputDirectory = 'dist',
    [string]$CompilerPath
)

$ErrorActionPreference = 'Stop'
foreach ($part in $Version.Split('.')) {
    if ([long]$part -gt 65535) { throw 'Windows version components must not exceed 65535.' }
}
if (-not $CompilerPath) {
    $compilerCommand = Get-Command ISCC.exe -ErrorAction SilentlyContinue
    if ($compilerCommand) {
        $CompilerPath = $compilerCommand.Source
    } else {
        $CompilerPath = Join-Path ${env:ProgramFiles(x86)} 'Inno Setup 6/ISCC.exe'
    }
}
if (-not (Test-Path -LiteralPath $CompilerPath -PathType Leaf)) {
    throw 'Install Inno Setup 6.3 or newer, or pass -CompilerPath pointing to ISCC.exe.'
}
$compiler = (Resolve-Path -LiteralPath $CompilerPath).Path
$archive = (Resolve-Path -LiteralPath $ArchivePath).Path
$outputPath = (New-Item -ItemType Directory -Force -Path $OutputDirectory).FullName
$stagingRoot = if ($env:RUNNER_TEMP) { $env:RUNNER_TEMP } else { [IO.Path]::GetTempPath() }
$stagingPath = Join-Path $stagingRoot ('pulse-installer-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $stagingPath | Out-Null
try {
    Expand-Archive -LiteralPath $archive -DestinationPath $stagingPath
    foreach ($required in @('Pulse.exe', 'flutter_windows.dll', 'WinSparkle.dll', 'licenses/WinSparkle/COPYING', 'data', 'msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll')) {
        if (-not (Test-Path -LiteralPath (Join-Path $stagingPath $required))) {
            throw "Missing Windows bundle component: $required"
        }
    }
    $script = Join-Path $PSScriptRoot '../installer/windows/pulse.iss'
    & $compiler "/DAppVersion=$Version" "/DBuildNumber=$BuildNumber" "/DSourceDirectory=$stagingPath" "/DOutputDirectory=$outputPath" $script
    if ($LASTEXITCODE -ne 0) { throw "Inno Setup failed with exit code $LASTEXITCODE" }
    $installer = Join-Path $outputPath "Pulse-$Version-windows-x64-Setup.exe"
    if (-not (Test-Path -LiteralPath $installer -PathType Leaf)) { throw 'Installer was not created.' }
    Write-Output "Built Windows installer: $installer"
} finally {
    # Only remove the unique temporary directory created by this invocation.
    $resolvedStaging = [IO.Path]::GetFullPath($stagingPath)
    $resolvedRoot = [IO.Path]::GetFullPath($stagingRoot).TrimEnd('\') + '\'
    if (-not $resolvedStaging.StartsWith($resolvedRoot, [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Temporary directory is outside the staging root.'
    }
    Remove-Item -LiteralPath $resolvedStaging -Recurse -Force
}

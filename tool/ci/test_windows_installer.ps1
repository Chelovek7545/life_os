param(
    [Parameter(Mandatory = $true)]
    [string]$InstallerPath,
    [Parameter(Mandatory = $true)]
    [string]$ArchivePath,
    [Parameter(Mandatory = $true)]
    [string]$Version,
    [string]$RegistrationId = '{E858C68F-BB7A-46D1-8CDE-C3667803EE64}',
    [string]$ShortcutName = 'Pulse'
)

$ErrorActionPreference = 'Stop'
# Do not overwrite an existing installation or a manually created Pulse shortcut.
$registryPath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\${RegistrationId}_is1"
$startShortcut = Join-Path ([Environment]::GetFolderPath('Programs')) "$ShortcutName.lnk"
if ((Test-Path -LiteralPath $registryPath) -or (Test-Path -LiteralPath $startShortcut)) {
    throw 'Pulse or its Start menu shortcut already exists. Use a disposable runner.'
}
$installer = (Resolve-Path -LiteralPath $InstallerPath).Path
$temporaryRoot = if ($env:RUNNER_TEMP) { $env:RUNNER_TEMP } else { [IO.Path]::GetTempPath() }
$testRoot = Join-Path $temporaryRoot ('pulse-setup-test-' + [guid]::NewGuid().ToString('N'))
$installPath = Join-Path $testRoot 'installed'
$reference = Join-Path $testRoot 'reference'
New-Item -ItemType Directory -Path $testRoot | Out-Null
Expand-Archive -LiteralPath $ArchivePath -DestinationPath $reference
$databaseMarker = Join-Path $testRoot 'tasks.sqlite'
Set-Content -LiteralPath $databaseMarker -Value 'User database must survive installation.'

for ($attempt = 1; $attempt -le 2; $attempt++) {
    $log = Join-Path $testRoot "install-$attempt.log"
    $process = Start-Process -FilePath $installer -ArgumentList @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/SP-', "/DIR=`"$installPath`"", "/LOG=`"$log`"") -WindowStyle Hidden -Wait -PassThru
    if ($process.ExitCode -ne 0) { throw "Installation failed. See $log. Exit code $($process.ExitCode)" }
    foreach ($file in Get-ChildItem -LiteralPath $reference -File -Recurse) {
        $relative = $file.FullName.Substring($reference.Length + 1)
        $installedFile = Join-Path $installPath $relative
        if ((Get-FileHash -LiteralPath $file.FullName).Hash -ne (Get-FileHash -LiteralPath $installedFile).Hash) {
            throw "Installed file differs from ZIP: $relative"
        }
    }
    if ((Get-ItemProperty -LiteralPath $registryPath).DisplayVersion -ne $Version) {
        throw 'Incorrect installed version in HKCU.'
    }
    if (-not (Test-Path -LiteralPath $startShortcut)) { throw 'Start menu shortcut was not created.' }
    $userFile = Join-Path $installPath 'user-created-note.md'
    if ($attempt -eq 1) { Set-Content -LiteralPath $userFile -Value 'Keep this note.' }
    if ((Get-Content -LiteralPath $userFile -Raw).Trim() -ne 'Keep this note.') { throw 'Reinstallation changed a user file.' }
}

$uninstaller = Join-Path $installPath 'unins000.exe'
$uninstallLog = Join-Path $testRoot 'uninstall.log'
$process = Start-Process -FilePath $uninstaller -ArgumentList @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', "/LOG=`"$uninstallLog`"") -WindowStyle Hidden -Wait -PassThru
if ($process.ExitCode -ne 0) { throw "Uninstallation failed. See $uninstallLog" }
if (Test-Path -LiteralPath (Join-Path $installPath 'Pulse.exe')) { throw 'Uninstallation left Pulse.exe behind.' }
if (Test-Path -LiteralPath $registryPath) { throw 'Uninstallation left the registration behind.' }
if (Test-Path -LiteralPath $startShortcut) { throw 'Uninstallation left the shortcut behind.' }
if ((Get-Content -LiteralPath $userFile -Raw).Trim() -ne 'Keep this note.') { throw 'Uninstallation changed a user file.' }
if ((Get-Content -LiteralPath $databaseMarker -Raw).Trim() -ne 'User database must survive installation.') {
    throw 'Installation or uninstallation changed the external database.'
}
Write-Output "Install, reinstall, payload integrity and data preservation passed. Logs: $testRoot"

param(
    [string]$Serial,
    [string]$Sdk = "$env:LOCALAPPDATA/Android/Sdk",
    [string]$Packages = 'build/android-packages'
)
$ErrorActionPreference = 'Stop'
$adb = Join-Path $Sdk 'platform-tools/adb.exe'
$signer = Get-ChildItem "$Sdk/build-tools/*/apksigner.bat" | Sort-Object FullName | Select-Object -Last 1
if (-not $signer) { throw 'Android build-tools not found' }
$device = @()
if ($Serial) { $device = @('-s', $Serial) }
$package = 'com.pulse.life_os'
$paths = & $adb @device shell pm path $package
if ($LASTEXITCODE) { throw 'Check adb devices -l and select one authorized device with -Serial' }
$base = $paths | Where-Object { $_ -match '^package:.*/base\.apk$' } | Select-Object -First 1
if (!$base) { throw 'Pulse package not found for the current Android user' }
& $adb @device shell dumpsys package $package | Select-String '^\s*version(Code|Name)='
function Get-PulseCertificate([string]$Path) {
    $certs = & $signer.FullName verify --print-certs $Path
    if ($LASTEXITCODE) { throw "APK verification failed: $Path" }
    $hashes = @($certs | Select-String '^Signer #\d+ certificate SHA-256 digest: ([0-9a-f]{64})$')
    if ($hashes.Count -ne 1) { throw 'Expected a single signing certificate' }
    return $hashes[0].Matches[0].Groups[1].Value
}
$oldJava = $env:JAVA_HOME
$temp = Join-Path ([IO.Path]::GetTempPath()) ("pulse-" + [guid]::NewGuid().ToString('N') + '.apk')
try {
    if (!$oldJava) { $env:JAVA_HOME = 'C:/Program Files/Android/Android Studio/jbr' }
    & $adb @device pull $base.Substring(8) $temp | Out-Null
    if ($LASTEXITCODE) { throw 'Cannot read installed base.apk' }
    $installed = Get-PulseCertificate $temp
    $expected = (Get-Content "$PSScriptRoot/../updates/android-cert.sha256" -Raw).Trim()
    Write-Output "Installed SHA-256: $installed"
    Write-Output "Permanent certificate matches: $($installed -eq $expected)"
    foreach ($apk in Get-ChildItem -LiteralPath $Packages -Filter 'Pulse-*-android*.apk' -File) {
        $hash = Get-PulseCertificate $apk.FullName
        Write-Output "$($apk.Name) certificate matches: $($hash -eq $installed)"
    }
} finally {
    $env:JAVA_HOME = $oldJava
    if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp }
}

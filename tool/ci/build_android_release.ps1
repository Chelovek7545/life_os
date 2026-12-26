param([switch]$TestMigration,
  [string]$Sdk = "$env:LOCALAPPDATA/Android/Sdk",
  [string]$OutputDirectory = 'build/android-packages')
$ErrorActionPreference = 'Stop'
if (-not (Test-Path 'android/app/build.gradle.kts')) { throw 'Run from the Pulse workspace' }
$version = (Select-String '^version: (\d+\.\d+\.\d+)\+' pubspec.yaml).Matches[0].Groups[1].Value
$signer = Get-ChildItem "$Sdk/build-tools/*/apksigner.bat" | Sort-Object FullName | Select-Object -Last 1
if (-not $signer) { throw 'Android build-tools not found' }
$vars = @('JAVA_HOME','PULSE_ANDROID_KEYSTORE','PULSE_ANDROID_KEY_ALIAS','PULSE_ANDROID_STORE_PASSWORD','PULSE_ANDROID_KEY_PASSWORD','PULSE_ANDROID_TEST_BUILD')
$old = @{}
foreach ($name in $vars) { $old[$name] = [Environment]::GetEnvironmentVariable($name) }
try {
    if (-not $env:JAVA_HOME) { $env:JAVA_HOME = 'C:/Program Files/Android/Android Studio/jbr' }
    $suffix = ''
    if ($TestMigration) {
        $env:PULSE_ANDROID_KEYSTORE = $null
        $env:PULSE_ANDROID_TEST_BUILD = '1'
        $suffix = '-migration-test'
    } else {
        $env:PULSE_ANDROID_TEST_BUILD = $null
        $env:PULSE_ANDROID_KEYSTORE = (Resolve-Path '.secrets/android/pulse-release.p12').Path
        $env:PULSE_ANDROID_KEY_ALIAS = 'pulse'
        $secure = Get-Content -LiteralPath '.secrets/android/store.dpapi' | ConvertTo-SecureString
        $env:PULSE_ANDROID_STORE_PASSWORD = [Net.NetworkCredential]::new('', $secure).Password
        $env:PULSE_ANDROID_KEY_PASSWORD = $env:PULSE_ANDROID_STORE_PASSWORD
    }
    & flutter build apk --release --no-pub
    if ($LASTEXITCODE) {throw 'APK build failed'}
    $apk = 'build/app/outputs/flutter-apk/app-release.apk'
    $cert = & $signer.FullName verify --print-certs $apk
    if ($LASTEXITCODE) {throw 'APK verification failed'}
    $expected = (Get-Content 'tool/updates/android-cert.sha256' -Raw).Trim()
    if (-not $TestMigration -and $cert -notcontains "Signer #1 certificate SHA-256 digest: $expected") {
        throw 'Unexpected signing certificate. Do not distribute this APK.'
    }
    New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null
    Copy-Item -LiteralPath $apk -Destination "$OutputDirectory/Pulse-$version-android$suffix.apk"
    $cert | Select-String 'certificate DN|certificate SHA-256 digest'
} finally {
    foreach ($name in $vars) { [Environment]::SetEnvironmentVariable($name, $old[$name]) }
}

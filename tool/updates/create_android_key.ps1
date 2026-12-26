$ErrorActionPreference='Stop'
$root = (Get-Location).Path
if (!(Test-Path 'android/app/build.gradle.kts')) {throw 'Run in Pulse workspace'}
$dir = Join-Path $root '.secrets/android'
if ((Test-Path $dir) -or (Test-Path 'tool/updates/android-cert.sha256')) {throw 'Signing material exists'}
New-Item -ItemType Directory -Path $dir | Out-Null
$user = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
& icacls.exe $dir /inheritance:r /grant:r "${user}:(OI)(CI)F" | Out-Null
if ($LASTEXITCODE) {throw 'ACL'}
$rng=[System.Security.Cryptography.RandomNumberGenerator]::Create()
$bytes=New-Object byte[] 36
$rng.GetBytes($bytes)
$rng.Dispose()
$env:PULSE_ANDROID_STORE_PASSWORD=[Convert]::ToBase64String($bytes)
try {
  ConvertTo-SecureString $env:PULSE_ANDROID_STORE_PASSWORD -AsPlainText -Force | ConvertFrom-SecureString | Set-Content -Encoding ASCII -LiteralPath '.secrets/android/store.dpapi'
  & 'C:/Program Files/Android/Android Studio/jbr/bin/keytool.exe' -genkeypair -noprompt -storetype PKCS12 -keystore '.secrets/android/pulse-release.p12' -alias pulse -storepass:env PULSE_ANDROID_STORE_PASSWORD -keyalg RSA -keysize 4096 -sigalg SHA256withRSA -validity 14610 -dname 'CN=Pulse Android Release, O=Pulse'
  if ($LASTEXITCODE) {throw 'Creating release keystore failed'}
  & 'C:/Program Files/Android/Android Studio/jbr/bin/keytool.exe' -exportcert -keystore '.secrets/android/pulse-release.p12' -alias pulse -storepass:env PULSE_ANDROID_STORE_PASSWORD -file '.secrets/android/release.cer'
  if ($LASTEXITCODE) {throw 'Exporting public certificate failed'}
  (Get-FileHash '.secrets/android/release.cer' -Algorithm SHA256).Hash.ToLowerInvariant() | Set-Content -Encoding ASCII -LiteralPath 'tool/updates/android-cert.sha256'
} finally { Remove-Item Env:PULSE_ANDROID_STORE_PASSWORD }

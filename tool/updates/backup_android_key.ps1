param(
    [Parameter(Mandatory)][string]$Destination,
    [string]$KeyTool = 'C:/Program Files/Android/Android Studio/jbr/bin/keytool.exe'
)
# Interactive only. keytool prompts for the new password twice without echoing.
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot/../..").Path
$dir = Join-Path $root '.secrets/android'
if ($Destination -notmatch '^[A-Za-z]:[\\/].+\.p12$') { throw 'Specify an absolute local .p12 path' }
$path = [IO.Path]::GetFullPath($Destination)
if ($path.StartsWith("$root\", [StringComparison]::OrdinalIgnoreCase) -or (Test-Path -LiteralPath $path)) {
    throw 'Choose a new backup file outside the repository'
}
if ([Console]::IsInputRedirected) { throw 'Run interactively in a terminal' }
$old = $env:PULSE_SOURCE_PASSWORD
try {
    $credential = Get-Content -LiteralPath "$dir/store.dpapi" | ConvertTo-SecureString
    $env:PULSE_SOURCE_PASSWORD = [Net.NetworkCredential]::new('', $credential).Password
    Write-Host 'Choose a long unique backup password. Store it separately from the backup.'
    & $KeyTool -importkeystore -srckeystore "$dir/pulse-release.p12" -srcstoretype PKCS12 -srcalias pulse -srcstorepass:env PULSE_SOURCE_PASSWORD -destkeystore $path -deststoretype PKCS12
    if ($LASTEXITCODE -or !(Test-Path -LiteralPath $path)) { throw 'Backup failed' }
    Write-Host 'Re-enter the backup password to verify the certificate.'
    $details = & $KeyTool -list -v -keystore $path -storetype PKCS12 -alias pulse
    $pin = (Get-Content "$PSScriptRoot/android-cert.sha256" -Raw).Trim()
    if ($LASTEXITCODE -or !(($details -join ' ').Replace(':','').ToLowerInvariant().Contains($pin))) {
        throw 'Backup verification failed'
    }
    Write-Host 'Encrypted backup verified.'
} finally {
    $env:PULSE_SOURCE_PASSWORD = $old
}

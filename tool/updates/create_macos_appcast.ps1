param(
  [Parameter(Mandatory)][ValidatePattern('^\d+\.\d+\.\d+$')][string]$Version,
  [Parameter(Mandatory)][ValidateRange(1,2147483647)][int]$BuildNumber,
  [string]$ArchivePath = "dist/Pulse-$Version-macos-adhoc.zip",
  [string]$OutputPath = 'dist/macos-appcast.xml',
  [string]$SigningKeyPath = '.secrets/updates/macos-ed25519.pem',
  [string]$OpenSSL = 'C:/Program Files/Git/usr/bin/openssl.exe'
)
$ErrorActionPreference = 'Stop'
$zip = Get-Item -LiteralPath $ArchivePath
if ($zip.Name -cne "Pulse-$Version-macos-adhoc.zip") {throw 'Release asset name mismatch'}
$pub = (Get-Content "$PSScriptRoot/macos-public-key.txt" -Raw).Trim()
$dir = New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString('N')))
try {
  $sig = Join-Path $dir.FullName 'signature'
  $der = Join-Path $dir.FullName 'public.der'
  [IO.File]::WriteAllBytes($der,([byte[]](0x30,0x2a,0x30,0x05,0x06,0x03,0x2b,0x65,0x70,0x03,0x21,0x00) + [Convert]::FromBase64String($pub)))
  & $OpenSSL pkeyutl -sign -inkey $SigningKeyPath -rawin -in $zip.FullName -out $sig
  if ($LASTEXITCODE) {throw 'Ed25519 signing failed'}
  & $OpenSSL pkeyutl -verify -pubin -inkey $der -keyform DER -rawin -in $zip.FullName -sigfile $sig
  if ($LASTEXITCODE) {throw 'Signature does not match the embedded macOS key'}
  $signature = [Convert]::ToBase64String([IO.File]::ReadAllBytes($sig))
  $url = 'https://github.com/Chelovek7545/life_os/releases'
  $date = [DateTime]::UtcNow.ToString('r',[Globalization.CultureInfo]::InvariantCulture)
  $xml = @"
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel><title>Pulse for macOS</title><link>$url</link><description>Stable updates</description>
    <item><title>Pulse $Version</title><pubDate>$date</pubDate>
      <sparkle:version>$BuildNumber</sparkle:version>
      <sparkle:shortVersionString>$Version</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>12.0</sparkle:minimumSystemVersion>
      <sparkle:releaseNotesLink>$url/tag/v$Version</sparkle:releaseNotesLink>
      <enclosure url="$url/download/v$Version/$($zip.Name)" length="$($zip.Length)" type="application/zip" sparkle:os="macos" sparkle:edSignature="$signature" />
    </item>
  </channel>
</rss>
"@
  [IO.File]::WriteAllText([IO.Path]::GetFullPath($OutputPath), $xml, [Text.UTF8Encoding]::new($false))
} finally {
  foreach ($path in @($sig,$der)) { if (Test-Path -LiteralPath $path) {Remove-Item -LiteralPath $path} }
  Remove-Item -LiteralPath $dir.FullName
}

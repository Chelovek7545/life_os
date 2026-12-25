param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^\d+\.\d+\.\d+$')]
    [string]$Version,
    [Parameter(Mandatory = $true)]
    [ValidateRange(0, 65535)]
    [int]$BuildNumber,
    [Parameter(Mandatory = $true)]
    [string]$SigningKeyPath,
    [string]$InstallerPath = "dist/Pulse-$Version-windows-x64-Setup.exe",
    [string]$ToolPath = 'build/windows/x64/WinSparkle-0.9.4/bin/winsparkle-tool.exe',
    [string]$OutputPath = 'dist/windows-appcast.xml'
)

$ErrorActionPreference = 'Stop'
$installer = Get-Item -LiteralPath $InstallerPath
$publicKey = (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'windows-public-key.txt') -Raw).Trim()
$signature = (& $ToolPath sign --private-key-file $SigningKeyPath $installer.FullName | Out-String).Trim()
if ($LASTEXITCODE -ne 0 -or $signature -notmatch '^[A-Za-z0-9+/]{86}==$') {
    throw 'WinSparkle signing failed.'
}
& $ToolPath verify --public-key $publicKey --signature $signature $installer.FullName
if ($LASTEXITCODE -ne 0) { throw 'Signature does not match the public key embedded in Pulse.' }

$namespace = 'http://www.andymatuschak.org/xml-namespaces/sparkle'
$settings = [Xml.XmlWriterSettings]::new()
$settings.Indent = $true
$settings.Encoding = [Text.UTF8Encoding]::new($false)
$writer = [Xml.XmlWriter]::Create([IO.Path]::GetFullPath($OutputPath), $settings)
try {
    $writer.WriteStartDocument()
    $writer.WriteStartElement('rss')
    $writer.WriteAttributeString('version', '2.0')
    $writer.WriteAttributeString('xmlns', 'sparkle', $null, $namespace)
    $writer.WriteStartElement('channel')
    $writer.WriteElementString('title', 'Pulse for Windows')
    $writer.WriteElementString('link', 'https://github.com/Chelovek7545/life_os/releases')
    $writer.WriteElementString('description', 'Stable Windows updates for Pulse')
    $writer.WriteStartElement('item')
    $writer.WriteElementString('title', "Pulse $Version")
    $writer.WriteElementString('pubDate', [DateTime]::UtcNow.ToString('r', [Globalization.CultureInfo]::InvariantCulture))
    $writer.WriteElementString('sparkle', 'version', $namespace, "$Version.$BuildNumber")
    $writer.WriteElementString('sparkle', 'shortVersionString', $namespace, $Version)
    $writer.WriteElementString('sparkle', 'minimumSystemVersion', $namespace, '10.0.17763')
    $writer.WriteElementString('sparkle', 'releaseNotesLink', $namespace, "https://github.com/Chelovek7545/life_os/releases/tag/v$Version")
    $writer.WriteStartElement('enclosure')
    $writer.WriteAttributeString('url', "https://github.com/Chelovek7545/life_os/releases/download/v$Version/$($installer.Name)")
    $writer.WriteAttributeString('length', $installer.Length.ToString([Globalization.CultureInfo]::InvariantCulture))
    $writer.WriteAttributeString('type', 'application/octet-stream')
    $writer.WriteAttributeString('sparkle', 'os', $namespace, 'windows-x64')
    $writer.WriteAttributeString('sparkle', 'edSignature', $namespace, $signature)
    $writer.WriteAttributeString('sparkle', 'installerArguments', $namespace, '/SILENT /SP- /NORESTART /PULSEUPDATE=1')
    $writer.WriteEndElement()
    $writer.WriteEndElement()
    $writer.WriteEndElement()
    $writer.WriteEndElement()
    $writer.WriteEndDocument()
} finally {
    $writer.Dispose()
}
Write-Output "Signed Windows appcast: $OutputPath"

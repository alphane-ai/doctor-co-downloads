param(
  [Parameter(Mandatory = $true)]
  [string] $PackagePath,
  [string] $OutDir = "dist"
)

$ErrorActionPreference = "Stop"
$ExpectedIdentity = "OpenAI.Codex"
$ExpectedPublisher = "CN=50BDFD77-8903-4850-9FFE-6E8522F64D5B"
$ExpectedArchitecture = "x64"

$package = Get-Item -LiteralPath $PackagePath
if ($package.Extension -notin @(".Msix", ".msix")) {
  throw "Expected an MSIX package: $PackagePath"
}

$signature = Get-AuthenticodeSignature -LiteralPath $package.FullName
if ($signature.Status -ne [System.Management.Automation.SignatureStatus]::Valid) {
  throw "Microsoft Store signature is not valid: $($signature.Status) $($signature.StatusMessage)"
}
if ($null -eq $signature.SignerCertificate) {
  throw "The MSIX has no signer certificate."
}
if ($signature.SignerCertificate.Subject -ne $ExpectedPublisher) {
  throw "Unexpected MSIX signer: $($signature.SignerCertificate.Subject)"
}
$issuer = $signature.SignerCertificate.Issuer.ToLowerInvariant()
if (-not $issuer.StartsWith("cn=microsoft marketplace ca") -or -not $issuer.Contains("o=microsoft corporation")) {
  throw "Unexpected MSIX certificate issuer: $($signature.SignerCertificate.Issuer)"
}

Add-Type -AssemblyName System.IO.Compression.FileSystem
$archive = [System.IO.Compression.ZipFile]::OpenRead($package.FullName)
try {
  $entry = $archive.GetEntry("AppxManifest.xml")
  if ($null -eq $entry) {
    throw "MSIX is missing AppxManifest.xml."
  }
  $reader = [System.IO.StreamReader]::new($entry.Open())
  try {
    [xml] $appxManifest = $reader.ReadToEnd()
  } finally {
    $reader.Dispose()
  }
} finally {
  $archive.Dispose()
}

$identity = $appxManifest.Package.Identity
$application = $appxManifest.Package.Applications.Application | Select-Object -First 1
if ([string] $identity.Name -ne $ExpectedIdentity) {
  throw "Unexpected package identity: $($identity.Name)"
}
if ([string] $identity.Publisher -ne $ExpectedPublisher) {
  throw "Unexpected Appx publisher: $($identity.Publisher)"
}
if ([string] $identity.ProcessorArchitecture -ne $ExpectedArchitecture) {
  throw "Unexpected package architecture: $($identity.ProcessorArchitecture)"
}
if ([string] $application.Executable -notin @("app/ChatGPT.exe", "app\ChatGPT.exe")) {
  throw "Unexpected application executable: $($application.Executable)"
}

$hash = (Get-FileHash -LiteralPath $package.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
$version = [string] $identity.Version
$moniker = $package.BaseName
$generatedAt = [DateTimeOffset]::UtcNow.ToString("o")

New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
"$hash  $($package.Name)" | Set-Content -Encoding ascii -LiteralPath (Join-Path $OutDir "SHA256SUMS.txt")

$manifest = [ordered]@{
  schemaVersion = 1
  generatedAt = $generatedAt
  source = [ordered]@{
    kind = "microsoft-store-verbatim-mirror"
    productId = "9PLM9XGG6VKS"
    packageIdentity = $ExpectedIdentity
    discovery = "Microsoft Store DisplayCatalog and FE3"
  }
  windows = [ordered]@{
    x64 = [ordered]@{
      version = $version
      packageMoniker = $moniker
      file = $package.Name
      contentLength = $package.Length
      sha256 = $hash
      publisher = [string] $identity.Publisher
      signerSubject = $signature.SignerCertificate.Subject
      signerIssuer = $signature.SignerCertificate.Issuer
      signatureStatus = [string] $signature.Status
      architecture = [string] $identity.ProcessorArchitecture
      executable = [string] $application.Executable
    }
  }
}
$manifestJson = $manifest | ConvertTo-Json -Depth 8
[System.IO.File]::WriteAllText(
  (Join-Path $OutDir "release-manifest.json"),
  $manifestJson,
  [System.Text.UTF8Encoding]::new($false)
)

[pscustomobject]@{
  Version = $version
  PackageMoniker = $moniker
  File = $package.Name
  ContentLength = $package.Length
  Sha256 = $hash
  SignatureStatus = [string] $signature.Status
  Signer = $signature.SignerCertificate.Subject
  Identity = [string] $identity.Name
  Architecture = [string] $identity.ProcessorArchitecture
  Executable = [string] $application.Executable
}

param(
  [switch] $Force
)

$ErrorActionPreference = "Stop"
$ProductId = "9PLM9XGG6VKS"
$PackageIdentity = "OpenAI.Codex"
$Architecture = "x64"

if (-not $env:GH_TOKEN) {
  throw "GH_TOKEN is required."
}

$resolverOutput = & dotnet run --project scripts/store-link -- $ProductId $Architecture $PackageIdentity
if ($LASTEXITCODE -ne 0) {
  throw "Microsoft Store resolver failed with exit code $LASTEXITCODE."
}
$linkLine = $resolverOutput |
  Where-Object { $_.StartsWith("$PackageIdentity`_", [StringComparison]::OrdinalIgnoreCase) } |
  Select-Object -First 1
if (-not $linkLine) {
  throw "Microsoft Store did not return an x64 $PackageIdentity package."
}

$parts = $linkLine -split "`t", 2
if ($parts.Count -ne 2) {
  throw "Microsoft Store resolver returned malformed output."
}
$packageMoniker = $parts[0]
$downloadUrl = $parts[1]
if ($packageMoniker -notmatch '^OpenAI\.Codex_(?<version>\d+\.\d+\.\d+\.\d+)_x64__2p2nqsd0c76g0$') {
  throw "Microsoft Store returned an unexpected package moniker: $packageMoniker"
}
$version = $Matches.version
$tag = "codex-app-$version"

$existingRelease = gh release view $tag --json tagName 2>$null
if ($LASTEXITCODE -eq 0 -and -not $Force) {
  Write-Host "Release $tag already exists; no download is needed."
  exit 0
}

New-Item -ItemType Directory -Force -Path dist | Out-Null
$packagePath = Join-Path dist "$packageMoniker.Msix"
Write-Host "Downloading official Microsoft Store package $packageMoniker"
Invoke-WebRequest -Uri $downloadUrl -OutFile $packagePath -MaximumRedirection 5

$report = ./scripts/verify-windows-package.ps1 -PackagePath $packagePath -OutDir dist
$report | Format-List
if ($report.Version -ne $version) {
  throw "Resolved version $version does not match verified Appx version $($report.Version)."
}

$latestJson = gh api "repos/$env:GITHUB_REPOSITORY/releases/latest" 2>$null
if ($LASTEXITCODE -eq 0 -and $latestJson) {
  $latest = $latestJson | ConvertFrom-Json
  if ([string] $latest.tag_name -match '^codex-app-(?<version>\d+\.\d+\.\d+\.\d+)$') {
    $latestVersion = [version] $Matches.version
    if ([version] $version -lt $latestVersion) {
      throw "Refusing to publish downgrade $version below current release $latestVersion."
    }
  }
}

$notes = @"
Official Microsoft Store ChatGPT/Codex desktop MSIX, mirrored byte-for-byte.

- Product ID: `$ProductId`
- Identity: `$PackageIdentity`
- Version: `$version`
- Architecture: `$Architecture`
- SHA-256: `$($report.Sha256)`
- Authenticode: `$($report.SignatureStatus)`
- Signer: `$($report.Signer)`

This repository is an independent mirror and is not affiliated with OpenAI or Microsoft. Always verify `SHA256SUMS.txt`, the Microsoft Marketplace signature, and the Appx package identity before installation.
"@

gh release create $tag `
  $packagePath `
  (Join-Path dist "SHA256SUMS.txt") `
  (Join-Path dist "release-manifest.json") `
  --title "ChatGPT/Codex Windows $version" `
  --notes $notes `
  --latest
if ($LASTEXITCODE -ne 0) {
  throw "GitHub Release publication failed."
}

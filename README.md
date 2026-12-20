# Doctor Co Downloads

Public, independently verifiable mirror of the original Microsoft Store ChatGPT/Codex desktop MSIX for Doctor Co.

## Download

Open the [latest release](../../releases/latest) and download:

- `OpenAI.Codex_<version>_x64__2p2nqsd0c76g0.Msix`
- `SHA256SUMS.txt`
- `release-manifest.json`

## Update policy

GitHub Actions checks Microsoft Store product `9PLM9XGG6VKS` once per day. It downloads and publishes only when a new x64 package version appears. A maintainer can also run **Sync official ChatGPT Codex MSIX** manually for an immediate check.

Every package must pass all of these gates before publication:

1. Microsoft Store DisplayCatalog and FE3 discovery.
2. Exact Appx identity `OpenAI.Codex`.
3. Exact x64 architecture and expected package family suffix.
4. Valid Microsoft Marketplace Authenticode signature.
5. Pinned Store publisher subject.
6. SHA-256 generation and release manifest publication.
7. Version downgrade rejection.

## Installation

Doctor Co downloads from two independent public GitHub repositories, verifies the package again locally, and installs the verified MSIX through Windows Appx deployment. Do not execute repackaged third-party installers.

## License and affiliation

See [NOTICE.md](NOTICE.md). The mirror automation source is licensed under **MIT + No Claude (`MITNC-1.0`, `LicenseRef-MITNC-1.0`)** — see [LICENSE](LICENSE) — and incorporates upstream MIT-licensed work adapted from Wangnov (`LICENSE-Wangnov-codex-app-mirror`). The mirrored OpenAI application package is not relicensed by this repository. This project is not affiliated with OpenAI or Microsoft.

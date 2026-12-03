# Release plan

Status: policy accepted in Round 7, including Pingu's rejection of the additional releasable-change guard. This records the release design; implementation and launch actions still await confirmation of the completed shared plan.

The validation matrix below records the Round 7 design. The current release
workflow runs one installed Linux smoke within a ten-minute validation budget.
See [repository automation](../automation.md) for current coverage and local checks.

## Package version and channels

Use independent package SemVer: first stable `1.0.0`, with `1.0.0-preview.N` if publishing before GA. Package version is separate from the .NET release documented. Use patch for corrections, minor for compatible recipe/capability additions, and major for incompatible public tool/contract or stable recipe-ID changes. Keep the reference Release Drafter label/version mechanism.

PIN-971's mandatory `targetVersion` on both MCP tools is an incompatible contract change and uses `major` classification. Clients that previously omitted it must send a supported release or deliberate `latest` on every call. Unpublished development candidates still use `1.0.0-preview.N`; this classification does not authorize a release or change the first stable/publication gates.

Preview publication is manual only. Pingu approved a separate pre-GA evidence boundary on 8 November 2026. First preview publication requires accountable comprehensive coverage plus eight foundations, complete offline guidance, source accuracy, fresh evidence, feasible local/no-cost checks, package/client evidence and the small manual evaluation. The exact exceptions in `content/preview-evidence.json` may retain pending proof for documented GA intent or explicitly labelled provisional reference material. Each exception binds the edition, canonical samples and metadata/Markdown hashes, describes its limitations and names the existing final-reconciliation owner. Provisional reference material does not promise a turnkey implementation when a supported host/registration contract is unresolved. A new or changed exception requires explicit reconciliation and review; preview status never turns source review, compilation or failed RC execution into successful behavior proof.

Publication selects the readiness check from the validated package version: `preview.N` uses the named preview exceptions; stable versions retain the strict pending-proof rejection and require actual GA reconciliation. Ordinary development builds are not publication checks. `eng/Test-PreviewReadiness.ps1` checks the separate boundaries, and `PlaybookReleaseReady=true` applies the selected check during real packaging, including `--no-build`. Keep the same verified artifact through install/offline/client checks and publication.

Apply the [native testing policy](../contributing.md#native-testing-policy): explicitly excluded unavailable-platform samples may remain source-reviewed and untested without blocking publication. Other missing/stale evidence, incomplete offline instructions and genuinely pending Human actions outside the named preview exceptions remain gates. Stable publication does not use the preview exceptions. This supersedes the earlier rule requiring all provisional/final-artifact execution before any preview, without approving package publication as part of an implementation PR.

Weekly stable draft publication starts only after the first manual stable release, at the accepted Sunday 18:17 UTC slot. Require an existing published stable release and a stable draft, checking both SemVer and GitHub release flags. The reference workflows' any-published-release gate would also count prereleases; this narrow channel-gate adjustment was accepted in Q46.

Preserve the standard reference weekly behavior: new commits on `main` plus a suitable draft can trigger publication, including documentation, CI, test, and maintenance changes. Pingu rejected the proposed shipped-path and empty-release-note guards in Q47. Do not add either guard or require a package-content difference. Retain the reference no-new-commits/no-draft safeguards and the independently accepted stable-channel gate.

## Identity and artifacts

Retain the existing `PinguApps/Playbook` GitHub repository, with `PinguApps.Playbook` for NuGet/solution/project and `playbook` for the CLI. The actual origin is `https://github.com/PinguApps/Playbook.git`; no rename is needed. This resolves the earlier requested repository identity before configuring links and NuGet trusted publishing.

Preserve the six workflow roles and NuGet OIDC pattern. Pack once; verify the actual artifact, pass the same package to the brief Windows/macOS smoke jobs, and push that verified artifact without repacking. This applies the already accepted packed-consumer evidence standard. Merging/releasing remains Pingu's responsibility unless explicitly requested; the accepted future weekly automation is distinct from permission to activate or publish now.

## Remaining preparation

Complete the source register and recipe breakdown; this planning map is not an exhaustive feature/API audit. Choose exact supported SDK, workload, package, and action pins during implementation using current official artifacts and the approved references. Confirm the actual NuGet package/trusted-publisher identity and GitHub schedule state before enabling publication. Report checks actually run and any missing client/platform evidence.

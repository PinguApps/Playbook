# Repository automation

Actions are SHA-pinned. Automated package checks run on one Blacksmith Linux job with a ten-minute time limit.

- On pull requests, `pr-validation.yml` cancels superseded runs and uses one Linux job with a ten-minute limit. Package-affecting changes build and pack `0.0.0-ci.<run-number>` and run one `HostSmoke` scenario against the installed package. Allowlisted docs changes run guards and inventory, with their result reported in the check on the PR head. GitHub test comments and check reporting are disabled for forks. Manual dispatch runs the installed smoke and retains the package artifact.
- `_run-tests.yml` builds and checks the package set in one Linux job. It installs the Linux payload and exercises MCP before uploading the eight packages and their SHA-256 manifest. Release callers also enforce release-ready evidence during pack. Use the local `eng/Verify.ps1` and the offline or native scripts for targeted deeper validation.
- `pr-labels.yml` reads category and version checkboxes on `pull_request` open and body edits. It never checks out PR code. Both template headings work. Unchecked boxes remove automatic labels, while the pinned action ignores labels previously added or removed by a person. Deleting a box leaves its label alone.
  Label forks and bot PRs manually. GitHub can suppress events during merge conflicts. After resolving one, edit and save the PR description with the classification boxes present to refresh labels. Pushing commits alone does not refresh them.
- `release-drafter.yml` updates the draft after main changes, starting the first stable draft at `1.0.0`, then using the usual major/minor/patch labels.
- `publish.yml` gets the version from the supplied release tag, validates against that tag, then downloads and checks the exact package set. It publishes the six platform payloads and the portable fallback using NuGet OIDC, then publishes the pointer package.
- `publish-release-draft.yml` retains the agreed Sunday 18:17 UTC schedule and any-new-main-commit behavior. It requires an explicit activation variable, a prior published stable release, and one newer stable draft. Preview releases cannot unlock weekly stable publishing.

The production project declares no package version. `eng/Test-Smoke.ps1` and `eng/Verify.ps1` have local development defaults; Actions passes its CI/release version explicitly through build and pack.

## Categories and package versions

Select a category and a version checkbox in the PR template. The automatic labeller
reads those checkboxes; Release Drafter groups merged PRs using those labels.
Dependency PRs receive `dependencies` from Renovate rather than a template checkbox.

| Example change | Labels | Draft section | Version after 1.2.3 |
| --- | --- | --- | --- |
| Correct recipe guidance | `docs`, `patch` | Documentation | 1.2.4 |
| Add a compatible recipe or capability | `feature`, `minor` | Features | 1.3.0 |
| Break a public tool contract or change a stable recipe ID | `feature`, `major` | Features | 2.0.0 |
| Fix a defect | `bug`, `patch` | Bug Fixes | 1.2.4 |
| Security correction | `security`, `patch` | Security | 1.2.4 |
| Dependency maintenance | `dependencies`, `patch` | Dependencies | 1.2.4 |
| Repository maintenance | `meta`, `patch` | Meta | 1.2.4 |

The highest version label across merged PRs wins; an absent version label defaults
to patch. Categories do not automatically imply a version increment. Package SemVer
is independent of .NET coverage: adding .NET 11 guidance does not imply package 11.
Before the first stable release, the workflow explicitly requests `1.0.0` for the
stable draft. Early previews are manually chosen `1.0.0-preview.N` prereleases,
subject to the [release readiness gates](planning/release-plan.md); neither a preview
nor a draft authorizes stable publication or activates weekly publishing.

`eng/Test-ReleaseDraft.mjs` exercises the actual pinned Release Drafter parser,
category matcher and version resolver against this repository's configuration.
It uses synthetic merged PRs and makes no GitHub writes. Run the PowerShell wrapper
with Node.js 24 and its bundled npm; it downloads the pinned upstream source and
installs its fixture dependencies with lifecycle scripts disabled.

```powershell
Set-Location -LiteralPath 'V:\_worktrees\Playbook\t3-747466ca'
& ./eng/Test-ReleaseDraft.ps1
```

Expect seven category/version examples and a final `PASS` summary. The fixture's
npm lock file and downloaded source remain under ignored `artifacts/`; these are
verification dependencies, outside the production package and automatic update
permissions. This checks draft content/version logic locally; hosted labelling
permissions and GitHub release writes require the normal hosted runs.

## Verification output

Use [the contribution check-selection and retention policy](contributing.md#choose-the-check-and-retain-its-result). Routine local output defaults to ignored `artifacts/`; CI keeps its existing artifact uploads. Report commands/results/limits in the PR rather than adding a ticket report. Required sample evidence and exceptional release/product proof remain durable and cannot depend solely on expiring CI artifacts.

## Pull request smoke coverage

`eng/Test-Smoke.ps1` builds both maintained root consumers with analyzers and warnings as errors. Normal build/pack content generation still checks all recipe metadata, canonical snippets and saved evidence freshness. It installs the actual package from a fresh local feed/cache outside the checkout, checks help/version, initializes MCP, discovers all three tools, lists recipes, retrieves one known ID with complete Markdown/applicability, checks canonical snippets, then verifies clean shutdown. Exactly one passing scenario is required; failed, skipped or empty test selections fail the job. Run recipe-specific scenarios locally when changing the recipe or its implementation.

PRs that only change the unserved paths listed in `eng/Get-PrValidationScope.ps1` run publication guards and the dependency inventory on the same job, without SDK setup, packing or installation. The PR results check reports those guards directly. The packed README, served recipes, samples, and every other path use installed smoke.

The dependency inventory runs on every PR. The real Renovate rule checks run for workflow, engineering, dependency policy/configuration, project/solution and shared build/package/SDK/tool changes. The classifier verifies the event's merge and parents against the checkout and compares both sides of a rename as separate paths. Uncertain classification runs installed smoke and the Renovate checks. Standalone manual validation also runs the policy check. Release validation uses the policy checks already exercised in PR validation.

The policy check also parses the publishing and validation YAML to check reusable-workflow permission contracts. The release-draft caller must grant `actions: read` through `publish.yml` to verification, even when publication is gated off: GitHub validates the composed workflow before evaluating job conditions. OIDC remains scoped to the publishing job and its reusable caller. See [PIN-1023 verification](https://github.com/PinguApps/Playbook/blob/e60419660a082da40dfc1bd8f0667401677c53f3/docs/verification/PIN-1023.md) for the reproduced failure and safe hosted validation.

Run the same smoke locally with PowerShell 7 and SDK 11.0.100:

```powershell
Set-Location -LiteralPath 'V:\_worktrees\Playbook\t3-4d84c6cb'
& ./eng/Test-Smoke.ps1
```

Expect the final `PASS: built, packed and installed the actual tool` message and one passed scenario in `artifacts/TestResults/smoke.trx`. PR smoke uploads that result and server runtime evidence. Manual and release validation upload all eight packages and their SHA-256 manifest for inspection or publication.

## Packed-host validation

Every automated package smoke uses a fresh local feed, NuGet cache, tool store and unrelated working directory. It compares the installed assembly with the assembly in the supplied package, exercises real stdio MCP and verifies clean shutdown. On release, pack also checks the saved release evidence before the smoke runs. The publishing job checks the hash manifest and embedded identities of the same eight packages.

The automated smoke covers the Linux x64 payload. Sample rebuilds, network-disabled checks, the Alpine fallback and other native payload checks are available through local `eng/Verify.ps1`, `eng/Test-Offline.ps1` and `eng/Test-BundledTool.ps1` as appropriate. Use the existing [native testing policy](contributing.md#native-testing-policy). Automated test results and runtime evidence are retained in `test-results`. The published workflow timing includes the build, smoke and artifact upload.

## Owner-controlled publication setup

No publication or schedule activation was performed while implementing these workflows. Before the first public release, complete the catalogue/client/evidence gates in the [release plan](planning/release-plan.md).

Configure the `NUGET_USER` Actions secret with the nuget.org profile name, and a NuGet trusted-publishing policy for owner `PinguApps`, repository `Playbook`, workflow file `publish.yml`, with no environment. Grant the policy permission to publish `PinguApps.Playbook` and the seven payload IDs under `PinguApps.Playbook.*`, including first-time package creation. See the [official NuGet setup](https://learn.microsoft.com/en-us/nuget/nuget-org/trusted-publishing).

After the first manual stable publication and a fresh organization schedule check, set the Actions repository variable `ENABLE_WEEKLY_PUBLISH` to `true` to activate weekly publishing. It is unset by default. Draft preparation can run before activation; it does not publish a package.

Repository settings: [Actions secrets and variables](https://github.com/PinguApps/Playbook/settings/secrets/actions), [NuGet trusted publishing](https://www.nuget.org/account/trustedpublishing), [workflows](https://github.com/PinguApps/Playbook/actions).

## Validate package publication safely

Manual `publish.yml` dispatch defaults `validate_only` to `true`. It resolves the
selected tag, enforces the release evidence gate and runs the installed smoke,
downloads `playbook-package` from this same run, and checks each of the eight
filenames, SHA-256 hashes and embedded NuGet IDs and versions. NuGet login and push
  are skipped. The selected `preview.N` version uses only the named, input-bound
  preview exceptions; stable versions reject pending proof. Missing required
  catalogue/evidence checks still fail validation. `validate_only` does not change
  that version-specific boundary. Explicitly disabling it is actual
publication and requires separate owner authorization.

Preview tags use `1.0.0-preview.N` and are accepted only by manual dispatch.
Published stable releases must have a stable tag and must not be marked prerelease.
Release Drafter continues to choose independent package SemVer from PR labels.
Publishing uses the current run's verified package set. The pointer is pushed
after all seven payload pushes succeed. Each push has a seven-minute timeout
to allow more time for bundled payload uploads. A duplicate or failed push stops
publication. If a run partially uploads a version, prepare a new version for
the next release attempt so its pointer cannot expose a mixed set.

Run local negative checks without accounts or publication:

```powershell
Set-Location -LiteralPath 'V:\_worktrees\Playbook\agent-788b14ab-a700d1594145d2ef'
& ./eng/Test-Publishing.ps1
# After full verification, inspect the same package set:
& ./eng/Test-Publishing.ps1 -Artifacts ./artifacts/packages/1.0.0-preview.1
```

The default check uses synthetic ZIPs to exercise the guards. Supplying
`-Artifacts` checks the real package set too. These checks do not establish NuGet login,
push, hosted runner success or release readiness. The existing package checks
remain responsible for installed tool behavior. Dispatch the **Publish NuGet
Packages** workflow on the reviewed branch with a release-ready tag containing
these publication checks and `validate_only: true` for safe hosted composition/artifact
validation. The tag must contain the release-ready version of `eng/Test-Smoke.ps1`
because verification runs the script from the tagged checkout.

For the separate Human trusted-publisher action, retain repository owner
`PinguApps`, repository `Playbook`, workflow filename `publish.yml` and **empty
environment** (the publishing job declares none). Package scope is
`PinguApps.Playbook`; `NUGET_USER` is the nuget.org profile that owns the policy,
not a persistent API key. The nested weekly caller uses this same publishing
workflow and publishes live when its owner-controlled activation and stable-draft
gates pass. `validate_only` applies only to direct manual dispatch; it does not
turn enabled weekly calls into validation runs. Check [NuGet's setup instructions](https://learn.microsoft.com/en-us/nuget/nuget-org/trusted-publishing)
when creating the policy. No account or publisher configuration is performed by
these checks. Weekly activation and first public/stable release gates remain
owner-controlled.

<!-- Temporary Auto Labeller verification only. -->

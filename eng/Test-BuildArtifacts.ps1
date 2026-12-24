[CmdletBinding()]
param([string]$Dotnet = 'C:\Users\pingu\AppData\Local\dotnetup\dotnet\dotnet.exe', [string]$Net10Dotnet = (Join-Path $PSScriptRoot '../artifacts/sdk10/dotnet/dotnet.exe'), [switch]$Record)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
. (Join-Path $PSScriptRoot 'Evidence.ps1')
$root = Split-Path $PSScriptRoot -Parent
$env:DOTNET_ADD_GLOBAL_TOOLS_TO_PATH = '0'
$paths = @{}
foreach ($scope in 'User','Machine') { $paths[$scope] = [Environment]::GetEnvironmentVariable('PATH',$scope) }
foreach ($release in '10','11') {
  $sample = "samples/net$release.0/BuildArtifacts/BuildArtifacts.csproj"
  $directory = Join-Path $root (Split-Path $sample)
  $selectedDotnet = if ($release -eq '10') { $Net10Dotnet } else { $Dotnet }
  Push-Location -LiteralPath $directory
  try {
    $sdk = (& $selectedDotnet --version | Out-String).Trim()
    $expected = (Get-Content global.json -Raw | ConvertFrom-Json).sdk.version
    if ($sdk -cne $expected) { throw "Wrong SDK: $sdk" }
    if ($release -eq '11') {
      if ($sdk -cne '11.0.101') { throw "Unexpected servicing SDK: $sdk" }
      $taskAssembly = Get-Item (Join-Path (Split-Path $selectedDotnet) "sdk/$sdk/Microsoft.Build.Tasks.Core.dll")
      $output = "$($taskAssembly.FullName) $($taskAssembly.VersionInfo.ProductVersion)" + [Environment]::NewLine
      $expectedEntries = @('BuildArtifacts.deps.json','BuildArtifacts.dll','BuildArtifacts.exe',
        'BuildArtifacts.pdb','BuildArtifacts.runtimeconfig.json','payload/','payload/departures.txt')
      $payload = 'bin/Release/net11.0/payload/departures.txt'
      $single = @('--disable-build-servers','-m:1','-nr:false')
      foreach ($mode in 'normal','repeat','changed') {
        $arguments = @('build','-c','Release','-t:ArchiveDispatch')
        if ($mode -ne 'normal') { $arguments += $single }
        if ($mode -eq 'repeat') {
          Set-Content obj/unpacked/retained.txt 'Extraction does not mirror'
          Set-Content obj/unpacked/payload/departures.txt 'Stale extraction'
        }
        if ($mode -eq 'changed') {
          $bytes = [IO.File]::ReadAllBytes((Join-Path $directory $payload))
          # Skip Build so it cannot copy the original over the changed output.
          $arguments = @('build','-c','Release','-t:PackAndRecoverDispatch') + $single
        }
        try {
          if ($mode -eq 'changed') { Set-Content $payload ('x' * 1MB) }
          elseif ($mode -eq 'repeat' -and !(Test-Path obj/dispatch.tar)) { throw 'Missing previous archive' }
          $output += "dotnet $arguments" + [Environment]::NewLine
          $output += & $selectedDotnet @arguments | Out-String
          $entries = & "$env:SystemRoot\System32\tar.exe" -tf obj/dispatch.tar
          if (Compare-Object $expectedEntries $entries -CaseSensitive) { throw "Wrong entries: $entries" }
          foreach ($entry in $expectedEntries) {
            if ($entry.EndsWith('/')) { continue }
            if ((Get-FileHash "bin/Release/net11.0/$entry").Hash -cne (Get-FileHash "obj/unpacked/$entry").Hash) {
              throw "$mode extraction differs for $entry"
            }
          }
          if ($mode -ne 'changed' -and (Get-FileHash $payload).Hash -ne (Get-FileHash payload/departures.txt).Hash) {
            throw 'Unexpected build payload'
          }
          if ($mode -ne 'normal' -and !(Test-Path obj/unpacked/retained.txt)) { throw 'Extraction removed unrelated file' }
          $output += "PASS $mode entries and bytes: $entries" + [Environment]::NewLine
        } finally {
          if ($mode -eq 'changed') { [IO.File]::WriteAllBytes((Join-Path $directory $payload),$bytes) }
        }
      }
    } else {
      $output = & $selectedDotnet build -c Release -t:ArchiveDispatch "-p:BuildDotnet=$selectedDotnet" | Out-String
      $original = (Get-FileHash payload/departures.txt).Hash
      if ((Get-FileHash obj/unpacked/payload/departures.txt).Hash -ne $original) { throw 'Payload differs' }
      $entries = & "$env:SystemRoot\System32\tar.exe" -tf obj/dispatch.tar | Out-String
      if ($entries -notmatch 'payload/departures.txt' -or $entries -match 'draft-late|private/crew') { throw "Wrong entries: $entries" }
      # Existing tar replacement and repeated extraction must both succeed.
      $output += & $selectedDotnet build -c Release -t:ArchiveDispatch "-p:BuildDotnet=$selectedDotnet" | Out-String
      $dll = "bin/Release/net$release.0/BuildArtifacts.dll"
      Set-Content obj/unpacked/retained.txt 'Extraction does not mirror'
      & $selectedDotnet $dll extract obj/dispatch.tar obj/unpacked
      $payload = "bin/Release/net$release.0/payload/departures.txt"
      $bytes = [IO.File]::ReadAllBytes((Join-Path $directory $payload))
      try {
        Set-Content $payload 'Changed departure sheet'
        & $selectedDotnet $dll archive "bin/Release/net$release.0" obj/dispatch.tar
        & $selectedDotnet $dll extract obj/dispatch.tar obj/unpacked
        if ((Get-FileHash $payload).Hash -ne (Get-FileHash obj/unpacked/payload/departures.txt).Hash) { throw 'Changed payload differs' }
        if (-not (Test-Path obj/unpacked/retained.txt)) { throw 'Extraction removed unrelated file' }
      } finally { [IO.File]::WriteAllBytes((Join-Path $directory $payload),$bytes) }
    }
    $globs = & $selectedDotnet build -t:ExplainDispatchInputs | Out-String
    foreach ($pattern in 'payload/**/*.txt','payload/private/**','payload/**/draft-*.txt') {
      if (-not $globs.Contains($pattern)) { throw "Missing pattern $pattern" }
    }
    if ($globs -notmatch 'Expanded files=payload[/\\]departures.txt\s*\r?\n') { throw "Wrong expanded files: $globs" }
    if ($release -eq '11') {
      $unset = & $selectedDotnet build -t:ExplainDispatchInputs '-p:MSBuildProvideItemGlobs=' | Out-String
      if ($unset.Contains('include=payload/')) { throw 'Unset property still reports globs' }
    }
    if ($Record -and $release -eq '11') {
      $receipt = Get-Content verification-evidence.json -Raw | ConvertFrom-Json -AsHashtable
      $receipt.sdk = $sdk
      $receipt.inputs = Get-EvidenceInputs $root $sample
      $receipt.recordedAt = [DateTimeOffset]::UtcNow.ToString('O')
      $receipt.sourceCommit = (& 'C:\Program Files\Git\cmd\git.exe' -C $root rev-parse HEAD).Trim()
      $receipt.sourceDirty = $true
      $receipt.command = "eng/Test-BuildArtifacts.ps1 -Dotnet '$Dotnet' -Net10Dotnet '$Net10Dotnet' -Record"
      $receipt.scope = 'Windows .NET MSBuild TarDirectory and Untar: exact entries, all file bytes, existing archive replacement, repeated extraction, changed file, retained unrelated destination file; authored patterns and excluded/draft controls. No imported graph, Framework MSBuild, reproducibility or hostile archive proof.'
      $receipt.workloadInfo = (& $selectedDotnet workload list | Out-String).Trim()
      $receipt.output = $output + $globs + "`nPASS: entries, bytes, replacement, repeated/changed extraction, retained file and glob controls"
      $receipt.sdkInfo = (& $selectedDotnet --info | Out-String).Trim()
      $receipt | ConvertTo-Json -Depth 40 | Set-Content verification-evidence.json
    }
  } finally { Pop-Location }
}
foreach ($scope in 'User','Machine') { if ($paths[$scope] -cne [Environment]::GetEnvironmentVariable('PATH',$scope)) { throw "$scope PATH changed" } }
Write-Host 'PASS: older/current archive and glob behavior; saved PATH unchanged'

# Create and extract build archives with MSBuild

## Goal

Package the Tidal freight dispatch application's build output into an uncompressed tar and recover its files. Keep the archive outside its input directory and choose overwrite behavior explicitly.

## Older approach

.NET 10 already provides the supported `System.Formats.Tar` directory APIs. The original helper deletes an existing tar before creation and overwrites matching files during extraction:

{{snippet:helper}}

{{snippet:older-project}}

{{snippet:older}}

## Newer approach

With **SDK 11.0.101** on Windows x64, use the inbox `TarDirectory` and `Untar` tasks in .NET-hosted MSBuild. The [servicing change](https://github.com/dotnet/msbuild/pull/15338) keeps Yield and Reacquire on the same thread around the blocking wait. Both tasks ran in the [released SDK](https://github.com/dotnet/dotnet/releases/tag/v11.0.101).

{{snippet:newer-project}}

{{snippet:newer}}

Only `payload/departures.txt` is copied from the fixtures. The archive includes the entire build output, including the executable, DLL, symbols and runtime files. Glob diagnostics do not select the inputs. The tar is uncompressed.

## Migration

1. Pin SDK 11.0.101 with roll-forward disabled in global.json. Check `dotnet --version` from the sample directory.
2. Import BuildRecipes.targets as shown above. Run `dotnet build -c Release -t:ArchiveDispatch` from `samples/net11.0/BuildArtifacts`. This builds first, replaces `obj/dispatch.tar` and extracts it into `obj/unpacked`.
3. Compare the entries and extracted bytes with the build output. Overwrite replaces the archive. Set `SkipUnchangedFiles="false"` to request extraction on every run. Unrelated destination files remain. Use a separate clean destination if you need an exact directory mirror.

### Fallback for SDK 11.0.100

Keep the TarFile helper and Exec target shown in the older approach. Both sample projects include the helper. For the affected SDK use the older target in place of the inbox target and pass `-p:BuildDotnet=<absolute-dotnet-path>` to the build. The helper runs in a separate process and needs a compatible runtime. It does not implement the inbox options for `SkipUnchangedFiles`, question mode or read-only overwrite policy.

SDK 11.0.100 supplies inbox `TarDirectory` and `Untar`, but the actual Windows GA invocation failed with MSB4018/MSB0001: `Cannot call Reacquire() on thread ... when Yield() was called on thread ...`. This is a GA observation, not an RC-only limitation. Ordinary compilation succeeded first; one build node and disabled node reuse did not repair execution.

The [immutable GA implementation](https://github.com/dotnet/dotnet/blob/297acf930fb0f5c07fd4e51d78e521b4ad2e5d1f/src/msbuild/src/Tasks/TarDirectory.cs) calls `BuildEngine3.Yield()` before asynchronous writes using `ConfigureAwait(false)` and calls `Reacquire()` in its finally block. That path permits continuation on another thread, consistent with the observed engine thread check. This source diagnosis does not establish a supported task invocation that avoids the failure.

## Constraints

Use trusted build artifacts. These checks do not establish hostile-path, link or archive-bomb safety, reproducible bytes, metadata normalization, read-only replacement or question mode. The inbox tasks require .NET-hosted MSBuild. Framework MSBuild and cross-target SDK combinations were not exercised.

## Evidence and limitations

On Windows x64, SDK 11.0.101 with .NET 11.0.1 and MSBuild 18.12.4 ran both inbox tasks normally and with `--disable-build-servers -m:1 -nr:false`. The sample check compares seven entries and all six files byte for byte, repeats extraction over stale output, replaces the archive with a changed payload and checks an unrelated file survives. SDK 10.0.403 exercises the older helper. No other servicing build is qualified here. The RC source is historical. Installed stdio checks cover guidance delivery only. PIN-967 owns wider final-candidate qualification.

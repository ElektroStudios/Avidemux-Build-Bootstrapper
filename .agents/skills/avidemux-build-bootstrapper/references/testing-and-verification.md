# Testing and verification

Separate AST/static inspection, offline fixtures, mocked integration, observed Windows/WSL/VMware setup, actual cross-build and Windows runtime tests. The inherited Bash engine was tested on Debian 13 and Ubuntu 26.04 by the maintainer. Record new observed results by host/build/WSL version, source commit, target, job count and artifact identity. Do not treat inherited evidence as proof of new backend execution.

## Fast fixtures (no installation or network)

```powershell
powershell.exe -NoProfile -File .\tests\Test-Bootstrapper.ps1
```

Parse the real script with the PowerShell AST and import top-level function definitions only. Test native quoting, empty/space-containing/trailing-backslash arguments, global WSL processor limit parsing, preserving unrelated settings, duplicate/malformed config, default all-core and explicit job count behavior, rejection of restricted guest CPUs, output manifest path/family validation and embedded payload checksums.

```bash
bash -n src/Linux/avidemux-build-bootstrapper.sh
bash -n tools/wsl-guest.sh
bash tests/test-mxe-target-selection.sh
bash tests/test-guest-protocol.sh
python3 tools/sync_embedded_payload.py --check
```

Guest protocol fixtures verify valid/invalid run identity, unfinished staging rejection, metadata requirement, target match and unique completed directory. Preserve the original target-selection/coverage fixture and add regression cases without weakening checks.

## Real Windows and WSL integration matrix

Use disposable conventional x64 Windows 10/11 VM snapshots with nested virtualization or a dedicated physical test machine. Include clean host without WSL, legacy inbox WSL, modern WSL without distro, existing unrelated WSL1/WSL2 distro, reserved-name collision, wrong registered path/version, owned prepared guest, partial import, missing marker, reboot pending, declined UAC, declined restart, authorized one-time resume, script identity mismatch, RunOnce path length fallback and resume before reboot. Check actual feature and WSL state, MSI signature rejection and stable guest identity. Parse the elevated PowerShell payload independently from the outer script. Exercise missing/disabled/pending Virtual Machine Platform, direct MSI download and signature errors, MSI failure and restart exit codes, declined UAC, and diagnostic replay into the original console. Confirm that setup.log and verbose wsl-msi.log survive elevated process exit. Do not unregister/convert unrelated distributions or perform forced restart. Confirm guest root operations remain limited and builds use `builder`.

Test Docker Hub OCI index with missing/duplicate amd64 descriptors, bad digests/sizes, gzip/config/diff ID mismatches, unsupported multiple layers, interrupted download and cache reuse, registry rate limits, valid real Debian Trixie import, incorrect Debian identity and ownership mismatch. Test path spaces on Windows, different output drive, NTFS VHDX path, unsupported/reparse/nested paths, ext4 guest checkout and rejected DrvFS path. Verify actual WSL native command argument/encoding behavior on Windows PowerShell 5.1, not just constructed strings.

Test 4/8/16/24+ host logical processors, no CPU config, restrictive `.wslconfig`, other sections/settings, existing equal count, malformed/duplicate keys, declined global shutdown, explicit `-AllowWslRestart`, actual post-shutdown guest CPU count, `-NoInstall`, explicit lower jobs, OOM diagnosis, optional memory and swap (including zero). Confirm WSL guest `nproc`, actual MXE `JOBS`, upstream `nproc` adapter and compiler process activity. Verify no hidden cap, host power modification or forced global shutdown. Other WSL workloads must remain unchanged unless shutdown was explicitly authorized.

Run actual Qt5, Qt6 and Both independently, clean guest then incremental reuse, switching families in both orders, `-NoInstall`, existing Linux checkout, `-UpdateSource`, cancellation during package build and compilation, failed native process, retained logs and recovered cache. Inspect actual ZIP CRC and PE headers, source revision, guest run marker, Windows output SHA-256, staging and published paths. Test copy failure, invalid/missing/duplicate manifest, wrong target, existing destination, successful `-ExportRun`, interruption and no overlapping run. Test Windows application launch, representative codec and plug-in functionality separately. Keep observations and logs, not speculative validation claims.

## Inherited Linux-engine regression matrix

Separate static inspection, parser and fixture tests, mocked integrations, observed Linux cross-builds and Windows runtime testing. Development testing on Debian 13 (Trixie) and Ubuntu 26.04 LTS is established by the maintainer. Treat historical results as evidence for the tested configuration, not as proof that subsequent changes pass. Record the environment, selected source revision, target, commands and actual outcomes for affected checks.

## Static and isolated fixtures

Run syntax checks and the repository's fast, offline regression harness:

```bash
bash -n src/Linux/avidemux-build-bootstrapper.sh
bash -n tests/test-mxe-target-selection.sh
bash tests/test-mxe-target-selection.sh
```

The harness sources the bootstrapper without invoking its main routine. It checks exact Qt5, Qt6 and Both package requests, unclassified/missing Qt families, legacy full-package state, missing coverage with `--no-install`, coverage merging in both orders, preservation of previously completed families, missing DLLs and incompatible state without mutation. Use temporary fixtures; do not install packages, download tools or build MXE in this harness. Extend coverage rather than changing tests to hide failures.

- CLI and repository: help, invalid arguments, explicit target, cancellation and no implicit default, `--assume-yes` constraints, `--no-install` conflicts, all parameters documented, git check-ignore, relative links and identical skill trees.
- Requirements: parser fixtures from the current upstream layout and malformed or ambiguous input, patch comparison using disposable Git fixtures, changed requirement fingerprint, unchanged full-list cache fingerprint across targets and selected-family native package requests.
- APT: simulate a candidate followed by substantial output, an epoch-prefixed version, Candidate: (none), unknown package, failed query and malformed nonempty response. Verify installed alternatives take priority and missing alternatives are selected correctly. Run read-only checks with real APT where available.
- Artifacts: ZIP validation with synthetic AMD64 and invalid PE files, missing runtime files, corrupt archives and stale output. Verify checksums and that a failed run leaves previous exports untouched.

## Linux integration matrix

Use disposable Debian and Ubuntu environments with supported APT repositories and ordinary user privileges. Cover missing packages, installed alternatives, optional universe, missing sudo, no-install restrictions and a low job limit. Test official clone, dirty/divergent update rejection, submodules, existing local checkout, first MXE build, second-run incremental reuse, interrupted build recovery, changed requirements and legacy explicit MXE reuse. Verify old caches remain untouched.

For changes affecting the pipeline, exercise relevant Qt5, Qt6 and Both builds, clean and incremental use, coverage expansion in both directions and reuse of the same compatible fingerprint. Confirm the actual MXE dependency graph and selected-family native tools, upstream patch application, auxiliary codec identity and fresh ZIP validation. Test cancellation, explicit nonzero errors, no-pause behavior, lock handling and retention of completed packages. Do not claim real MXE compilation from isolated package-selection or coverage fixtures.

## Windows output verification

Test the relevant generated Windows x64 distributions on supported Windows environments: application launch, plug-ins and representative codecs. Verify ZIP contents, runtime dependencies and generated checksums. Record functional outcomes separately from Linux compilation and structural artifact checks. Do not extrapolate tested combinations to all host releases, Windows versions, codecs or subsequent changes.

## VMware and removed-feature regression matrix

Run the offline PowerShell fixture for Auto selection with missing/disabled/enabled VirtualMachinePlatform, explicit backend rejection, memory/CPU policy and CIDATA FAT16 image layout. On a conventional Windows host and a reduced NTLite Windows 10 build 19045 host, verify Auto does not invoke feature servicing on the latter, explicit VMware never runs WSL, and explicit WSL fails clearly. Exercise VMware missing/installed, WinGet unavailable/install failure, official SHA-512 mismatch, partial VM creation, seed visibility/NoCloud, NAT/APT, EFI boot, filesystem growth, swap, guest marker, DPAPI account boundary, seed removal, 16+ vCPU exposure and actual nproc. Verify guest command upload, log/status polling, nonzero exit, interruption/cancellation, wrong marker, restart and separate backend caches. Test copy failure, manifest mismatch, retry export and existing destination. Build Qt5, Qt6 and Both with the same guest and verify incremental reuse and Windows runtime separately. Do not claim real backend execution from offline fixtures.

## Backend entry-point parameter regression

In addition to resolver-only fixtures, execute the actual script parameter block and top-level initialization with the real `New-Plan` and a mocked unavailable Windows feature. The fixture replaces only the final executable entry point, so no provisioning or network access occurs. Verify that an omitted `-Backend` remains Auto, explicit Auto and VMware remain unchanged, VMware avoids the WSL probe, and explicit WSL rejects the missing feature. Verify interactively on the NTLite host that choosing Qt6 without specifying a backend reaches VMware configuration, and that a pending WSL restart does not block VMware. Keep requested backend and selected dispatch state distinct.

## VMware resource policy regression

Test new guest default disk 100 GB, explicit smaller/larger capacities, rejection of a disk smaller than the source image, filesystem growth relative to the selected capacity (including 50 GB and 100 GB disks with smaller usable filesystems), low free-space warning, 60% of available RAM rounded down to whole GiB, current available RAM and minimum host-headroom caps, explicit RAM override, low available RAM and default zero swap. Verify existing disk, explicit RAM and swap are reported and reused without mutation, and no WSL settings change. Confirm the effective guest CPU count and all-job default remain unchanged. Actual peak MXE disk/RAM usage depends on the selected upstream graph; record measured usage separately.

## Windows download transport regression

Use offline fixtures to verify native curl arguments (including paths with spaces, HTTPS-only redirects, native meter and no insecure/config overrides), curl-first transport selection, authenticated fallback without BITS, no fallback after a curl failure, public BITS fallback and final web fallback with scoped progress suppression. Verify exact shared helper inclusion in the elevated installer, independently parse the expanded payload, round-trip compressed setup code and check encoded command length. Test actual Windows PowerShell 5.1 downloads with curl present/absent, BITS unavailable and failing, a redirecting OCI blob, TLS/HTTP errors, interruption, truncated transfers, digest/size mismatch, valid cache reuse, and the WSL MSI signature check. Verify no unrelated BITS jobs or user profiles are changed. Compare observed elapsed time and native progress with the old downloader on the same host/server; do not claim a fixed speedup from offline tests.

Reproduce the Windows `bad output glob` incident with the actual default VMware cache path shape (128-character SHA-512, `.raw`, GUID suffix, `.part`). Assert that the old staging name exceeds MAX_PATH, that the final name is preserved, and that new staging leaves are short, unique and in the same directory. Check actual `ProcessStartInfo` working directory, literal relative output argument, `--globoff`, paths with spaces and brackets, and authenticated stdin. Check the same helper is included in the elevated installer and that RAW/OCI staging and rootfs decompression use short names. On Windows, run an actual transfer with the inbox curl build and verify cache promotion, digest mismatch cleanup and reuse.

## Native process result regression

Run the actual `Invoke-Native` with a local Windows PowerShell child emitting separate stdout and stderr, success and nonzero exit status, stdin and empty stderr. Assert exact output cardinality, field values, normal error behavior, and no success-stream objects for uncaptured success. Test `Invoke-Vmrun` rejection of a deliberately contaminated native result without starting VMware. On the maintainer host, resume the published guest after disk conversion and verify the first `vmrun list` succeeds; check that a verified cached image is reused if VM creation needs to be repeated.

VMware startup recovery fixtures must exercise the actual recovery function with mocked vmrun, diagnostic writer and running-state query: successful headless start; headless failure with stopped guest and successful visible retry; failure but already running; both attempts fail with separate reports; unknown state prevents retry. Test real Workstation first power-on and restart after seed detach separately; capture actual power-on dialog and vmware.log when a start fails. Never infer the cause solely from `The operation was canceled`.

Test 48 GiB installed and 16 GiB available with 9 GiB expected. Exercise automatic reuse, legacy records, manual overrides and no-install. Check pending repair, valid slots, duplicate keys, backups and idempotence. Test successful builds, failed builds, export retries, pre-running guests, invalid state responses and failed shutdown. Verify actual power-off and lock release on Workstation separately.

Run both tests/*.sh suites, bash -n for each shell file and python3 tools/sync_embedded_payload.py --check. Confirm standalone publication uses a dated directory while private guest result markers retain their exact target.

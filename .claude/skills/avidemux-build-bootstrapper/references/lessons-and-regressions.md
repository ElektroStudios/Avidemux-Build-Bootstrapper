# Lessons and regression boundaries

## Inherited engineering safeguards

The original personal Ubuntu and Debian scripts selected a fixed fork/PR revision and included unrelated guest integration setup. Do not reintroduce those behaviors: users prepare their host or guest integration before running the build bootstrapper. Separate host compatibility from source and toolchain resolution. No distribution-version whitelist or silent package substitution. Do not infer universal compatibility from the .sh extension.

MXE can take hours to build: preserve downloaded archives and completed packages, avoid wholesale rebuilding or relocating compiled caches, and keep a direct explicit reuse option. File existence alone cannot establish codec compatibility; retain upstream-derived identity and selected hashes. Never patch Avidemux source automatically; apply only supported upstream MXE patches. Translation compilation needs native lrelease and a stable QTDIR; Windows tools cannot substitute. Distinguish application build outputs from persistent toolchain and previous exports. The upstream logs are fixed in /tmp; serialize and preserve diagnostics. Preserve the upstream Qt5 and Qt6 build and packaging paths and use the same artifact acceptance criteria for both.

## Observed failures and corresponding safeguards

### APT candidate detection

Ubuntu 26.04 reported many ordinary packages as unavailable after apt-get update. The original apt-cache | grep -q check could return false negatives under pipefail when grep closed the pipe early. Capture complete policy output before parsing; test an APT producer that continues writing after the Candidate line. The parser correction is a safeguard for APT detection, not a substitute for testing the full toolchain on each supported configuration.

### Selective Qt provisioning and cache coverage

The original bootstrapper requested the full upstream MXE package list even for a single Qt target. This wastes hours on the unselected family. Always filter Make requests by the selected target, retain common packages and shared caches, and test that switching targets extends coverage without rebuilding or invalidating existing compatible caches. Do not equate the full requirement list used for identity with the subset requested for an individual build. Preserve legacy completed states and record additional coverage only after successful provisioning and selected-file probes. Use the offline regression harness in [Testing and verification](testing-and-verification.md) to protect these contracts.

## Established validation and future regression work

Development testing was performed on Debian 13 (Trixie) and Ubuntu 26.04 LTS, as documented by the maintainer. Preserve that established evidence. For subsequent changes, use the affected cases in [Testing and verification](testing-and-verification.md), record actual outcomes and distinguish host provisioning, cross-compilation, packaging and Windows runtime behavior. Previous successful checks are not a substitute for regression testing modified code.

## WSL migration requirements

The initial Windows coordinator deliberately embeds the verified published Bash engine and regression harness. The prior Debian/Ubuntu tests are historical Linux-engine evidence, not proof of the new Windows orchestration. Preserve inherited safeguards rather than copying platform-specific rules from Nyrna or OpenHashTab indiscriminately. Upstream explicitly requires a case-sensitive build filesystem and its MXE devcontainer selects Debian Trixie; retain this choice and build on ext4. Do not use a generic Store distro that may advance to a different Debian release, Windows-host compilation paths, disposable per-run VHDX, or full upstream Dockerfile with unrelated tools. All host logical CPUs are mandatory by default; do not trade away the maintainer's explicit performance requirement through a hidden job cap. Test global WSL shutdown consent and preservation of other distributions separately. Future implementation refinements are requirements until demonstrated by actual tests, not recorded historical successes.

## Elevated Windows setup diagnostics

A Windows 10 Pro run stopped during WSL installation with exit 1, but the original elevated child process did not return its detailed diagnostics to the caller. The precise underlying failure was not established. Preserve setup logs across elevation, expose native and Windows Installer diagnostics, and use the documented direct signed MSI route when modern WSL is missing. Do not infer firmware, network or component-store failure from exit 1 alone.

The subsequent Windows 10 Pro build 19045 run reported HRESULT 0x800F080C: VirtualMachinePlatform unknown. The maintainer confirmed NTLite had removed WSL2 and virtualization components; even Get-WindowsOptionalFeature enumeration failed. This is not a disabled feature or failed MSI installation. Auto must probe availability before confirmation and choose VMware on absent/unqueryable components; explicit WSL must report the missing platform without repeated servicing attempts. The installed VMware backend does not need VirtualMachinePlatform. Preserve the full logical-CPU contract and separate persistent disks.

## Backend parameter shadowing regression

On the maintainer's NTLite Windows host, the dual-backend release still reported the explicit WSL missing-platform error immediately after interactive target selection. The top-level `$script:Backend = 'WSL'` assignment overwrote the public `$Backend` script parameter before `New-Plan` ran, because both refer to the same script scope. This also defeated explicit VMware selection. Keep the requested parameter separate from `$script:SelectedBackend`, which is initialized without a backend and populated only after resolution. A saved WSL restart plan must block only new WSL execution, never the independent VMware path. Function-only tests of `Resolve-BuildBackend` did not exercise the faulty initializer. Preserve a regression fixture executing the actual parameter block, initialization and `New-Plan` for omitted/explicit Auto, explicit VMware and explicit WSL with the unavailable-platform probe mocked.

## VMware resource defaults

The initial 75% RAM, 250 GB virtual disk and 16 GiB swap defaults were planning choices, not measured requirements. The maintainer initially requested a 50 GB default virtual disk and no unnecessary disk-backed swap, then revised the default capacity to 100 GB and automatic guest RAM to 60% of available memory. Bound that RAM target by available memory and documented Windows headroom, allow explicit overrides, report actual settings, and preserve existing VMs. The previous 80 GB parameter minimum and fixed 50 GiB filesystem-size gate prevented a 50 GB virtual disk; validate against the chosen capacity instead. Do not equate sparse virtual capacity with physically allocated disk space, or promise that any default capacity guarantees completion of all MXE package graphs.

## Windows PowerShell 5.1 download performance

A real VMware provisioning run took excessively long while downloading the multi-GB Debian RAW disk with `Invoke-WebRequest` and continuously rendering its progress indicator. Native `curl.exe` now handles large host downloads with real transfer progress; BITS foreground transfer and a progress-disabled web cmdlet are fallback paths only. Do not reintroduce the slow web progress renderer, arbitrary buffer tweaks, silent retry through another transport after a curl failure, or profile-dependent fixes. Preserve cache promotion and checksum/signature checks. Follow [Safety and integrity](safety-and-integrity.md) for registry credentials and elevated downloads. Actual transfer speed depends on the network and server.

A subsequent VMware run failed before transferring any bytes with `Warning: bad output glob` and curl exit 3. On the maintainer's default Windows path, combining the 128-character SHA-512 cache filename with a GUID suffix made the output path 268 characters long. Curl's Windows output-name sanitizer can misreport long paths as URL glob errors (see [curl issue #20044](https://github.com/curl/curl/issues/20044)). Use a short operation-owned staging leaf in the same cache directory, `--globoff`, and an explicit curl working directory with a relative output leaf. Preserve the final digest-named cache files and their verification; never disable integrity checks to work around path handling.

## Native capture result contract

After the curl path fix, the maintainer downloaded the 3072 MiB Debian RAW image in 50 seconds, converted the VMDK successfully and expanded its virtual capacity. The next reported failure was a missing `Code` property while the stage still described disk preparation. The first captured `vmrun list` after VM publication uses `Invoke-Native`; its two unconsumed `GetAwaiter().GetResult()` calls can leak runtime task-completion objects into the success stream. Suppress both returns explicitly and enforce a single structured native result at the VMware boundary. Label the subsequent guest-state check separately from disk preparation. Preserve the verified RAW cache and published VM ownership record. Confirm the diagnosis with actual Windows process capture and a VMware rerun; the missing-property message alone does not identify a stack frame.

## VMware power-on cancellation

The maintainer confirmed the native capture fix: an existing 100 GB sparse VMware guest with 16 vCPUs and 28672 MiB RAM reached the power-on stage, then `vmrun start` returned -1 / `Error: The operation was canceled`. This establishes failure before confirmed guest boot, not its root cause. The invocation already uses `-T ws`. Capture per-attempt power-on diagnostics, inspect the actual running state, and try one visible start only when stopped. Preserve the existing guest and verified image; do not recreate or reduce resources to hide the failure.

## Windows path regression checks

Use compact VMware creation and export directories. Check archive paths in both the temporary and published Windows folders for WSL and VMware. Windows paths may contain spaces. Use a short `-DistDir` for exports. Linux guest paths and the MXE cache are unchanged. Exercise `tests/Test-Layout.ps1` at the 259/260 file and 247/248 directory boundaries. Keep staging under the selected parent and use a 12-digit random hexadecimal suffix with collision checks.

## Compact paths and cache reuse

New cache names for Debian disk images and OCI downloads use 16 hexadecimal digits of the digest. The bootstrapper checks the full digest and can reuse existing files with longer names. Run `tests/Test-Layout.ps1` for legacy cache reuse and path limits. 

## E1000e and shutdown

The Workstation dialog reported "No PCIe slot available for Ethernet0". The earlier generic vmrun error did not identify this missing topology. Keep pciBridge0 and the four PCIe root ports in generated VMX files. Reproduce the failed first boot with an invalid NIC slot in the offline fixtures.

Closing the Workstation UI does not confirm guest shutdown. A .vmem file is distinct from Linux swap. Never remove memory or lock files to recover space. Request a soft stop of the exact VM started here and report failures.

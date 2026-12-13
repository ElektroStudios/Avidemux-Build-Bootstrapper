# Repository and contracts

The Windows entry point is an interactive standalone Windows PowerShell 5.1 coordinator for building the official Avidemux Windows x64 portable distributions through a dedicated Debian 13 (Trixie) guest using WSL2 or VMware. The selected base matches upstream `.devcontainer_mxe64/Dockerfile`. The inherited Linux engine is `src/Linux/avidemux-build-bootstrapper.sh` (Git blob `7a7178691436e99dd5707f4fef1895357d70dcf7` at initial migration). The published `.ps1` embeds both engine and guest protocol, verified by SHA-256. No Git, Bash, compiler, Python, Docker or desktop Linux installation is required on the Windows host. Maintainer-only Python regenerates the embedded bytes. Preserve engine source and tests; do not silently fetch mutable scripts from another repository at runtime.

Maintain `src/Windows/avidemux-build-bootstrapper.ps1`, `src/Linux/avidemux-build-bootstrapper.sh`, `tools/wsl-guest.sh`, `tools/sync_embedded_payload.py`, `README.md`, `AGENTS.md`, `CLAUDE.md`, `.gitignore`, `.gitattributes`, test fixtures and identical `.agents`/`.claude` skill trees. Maintain version metadata unless the maintainer requests a bump. Preserve the existing Bash contracts including Debian/Ubuntu capability detection; the Windows coordinator deliberately owns one Debian Trixie guest per backend, not arbitrary pre-existing Linux hosts.

Windows targets: Qt5, Qt6, Both. Explicit menu input; no Enter default; 0 cancels. Confirmation precedes provisioning. `-AssumeYes` requires explicit target (or export run); does not authorize global WSL changes or reboot. `-RepoDir` and `-MxeRoot` are canonical Linux ext4 paths, not Windows paths. `-UpdateSource` is standalone-only. `-NoInstall` disables backend, guest, host and toolchain provisioning and resource mutation, not ordinary Git/build network access. Preserve `-Backend` (Auto/WSL/VMware), `-VmDiskGB` (initial VMware disk), `-Target`, `-BaseDir`, `-DistDir`, `-RepoDir`, `-MxeRoot`, `-Jobs`, `-UpdateSource`, `-NoInstall`, `-AllowWslRestart`, `-MemoryGB`, `-SwapGB`, `-RestartIfNeeded`, `-AssumeYes`, `-NoPause`, `-Resume`, `-ExportRun`, `-Help`. Keep help/README/parser consistent.

Windows storage defaults to `%LOCALAPPDATA%/Avidemux-Build-Bootstrapper/environment` (`instance.json`, `downloads/`, `wsl/ext4.vhdx`). Separate output directory defaults to `avidemux-build/` beside the coordinator. Guest is `Avidemux-Build-Debian`, user `builder`, fixed ext4 workspace `/home/builder/avidemux-workspace`. Stable engine path, source `avidemux2/`, `avidemux-toolchain/`, unique `runs/<run-id>/dist/` and immutable engine cache identities. Do not change these paths incidentally: compiled MXE and CMake objects contain absolute paths. Do not adopt or mutate a same-named unrelated distro. Keep ownership and registration checks. Preserve previous outputs, source history, local changes and completed toolchains.

All Windows logical CPUs are the default. Compare effective guest `nproc` with Windows logical processor inventory; do not start a silently restricted build. Only an explicit `-Jobs` override reduces compiler jobs. Global WSL changes require authorization; no system power/clock/thermal modifications. See [WSL provisioning](wsl-provisioning.md) and [Windows/Linux interoperability](windows-linux-interop.md).

The supported delivery is validated Windows x64 portable ZIPs, Linux-generated `build-info.txt` and `SHA256SUMS.txt`, backend provenance and available run logs. Windows export is staged and verified, never overwriting previous outputs. `-ExportRun` reuses a completed guest result without provisioning or compiling. No Linux native, x86, ARM64 or Windows installer targets unless separately designed and tested. Keep optional agent instructions and regression fixtures out of runtime dependencies. Preserve genuine artwork/screenshots if later supplied; do not fabricate them.

Use -BaseDir to select older storage in place. VMware owns `vmware/instance.json`, `vmware/avidemux.vmx`, `vmware/debian.vmdk` and `vmware-downloads/` under the same base directory. Backend caches are independent. `-Backend Auto` selects a compatible backend before confirmation; explicit WSL on a missing/unqueryable platform fails with a VMware alternative. `-ExportRun` requires explicit backend when both caches exist. New VMware guests target 60% of available RAM, bounded by currently available RAM minus 2 GiB and installed RAM minus 4 GiB, rounded down to whole GiB, with explicit overrides. Default disk capacity is 100 GB, and default additional guest swap is zero. Recalculate only for eligible automatic guests. Use all host logical CPUs. See [VMware provisioning](vmware-provisioning.md).

## Console input

Read an entire line with `Read-Host`. Wait for Enter before acting on a menu selection or Y/N confirmation. Reject blank input and invalid or multiple choices. Never use a default or act on a single keystroke. Keep 0 as an explicit exit. Print one blank line after each response and avoid a second separator when a stage follows. Test the menu in a terminal, including editing a choice before pressing Enter.

## Output, dependencies and verification

Display CPU counts, memory limits and transfer sizes using regional number formatting. Keep command arguments and stored identifiers unchanged.

Maintain the matching `tools/wsl-guest.sh` source for the embedded guest payload and extend offline menu checks. Windows exports remain separate from the Linux build workspace.

Use regional grouping for displayed counts and sizes. Keep versions, checksums, identifiers and machine inputs literal. Run the offline scripts in `tests/` individually with `-NoProfile` (`Test-Bootstrapper.ps1`, `Test-Downloads.ps1`, `Test-Menu.ps1`).

## Git working tree

Keep bootstrapper reports, backups and private packaging stages outside the upstream checkout. Never edit upstream Git ignore rules, index or tracked files to hide generated artifacts. Compare Git status before and after a repeated build, including untracked files. Preserve pre-existing changes and recovery files. Keep Windows exports under the ignored avidemux-build directory and guest data separate from the Linux checkout. Run `tests/Test-GitStatus.ps1` with Git available.

## Repository layout

Keep `src/Windows/avidemux-build-bootstrapper.ps1` self-contained and keep `tests/` at the repository root. Update README links, test paths and `.sonarcloud.properties` together. Run `tests/Test-Layout.ps1` after layout changes. Anchor standalone paths to the script directory even inside `src/Windows/`. Never use the presence of tests or a README to select the parent directory. Preserve explicit overrides and upstream checkout behavior. Keep both standalone asset names consistent with src/.

## Direct Linux builds

Publish `src/Linux/avidemux-build-bootstrapper.sh` as a standalone entry point alongside `src/Windows/avidemux-build-bootstrapper.ps1`. Build Windows x64 ZIPs on either host. Run Bash as a normal user on x86-64 Debian, Ubuntu or compatible APT/dpkg hosts. Use sudo only for missing host dependencies and authorized Ubuntu repository changes. Never install guest integration tools on a native Linux host.

Keep the standalone source, toolchain and output beside the script. Use an existing Git root when explicitly selected or when it contains the script. Default toolchain and output then sit beside that checkout. Validate short separate Linux paths before prompting. Keep Qt5, Qt6, Both and 0 to exit. Preserve --repo-dir, --base-dir, --dist-dir, --mxe-root, --target, --update-source, --no-install, --enable-universe, --jobs, --assume-yes, --no-pause and --help.

Use the same public timestamp on both hosts. Only the guest protocol sets AVIDEMUX_GUEST_RUN=1 for its private target-bearing result marker. Keep the stable private guest engine path and the legacy cache header for compatibility. Regenerate embedded payloads after editing either Bash file.

Keep `src/Windows/avidemux-build-bootstrapper.ps1` and `src/Linux/avidemux-build-bootstrapper.sh` standalone. The Windows script embeds the Linux entry point and `tools/wsl-guest.sh`. After editing either Bash source, run `python3 tools/sync_embedded_payload.py` and verify with `--check`. Neither entry point reads the tools directory at runtime. Keep host and guest CPU counts together, followed by installed, available and allocated RAM in GiB.

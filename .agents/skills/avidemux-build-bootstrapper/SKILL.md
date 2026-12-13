---
name: avidemux-build-bootstrapper
description: Maintain the standalone Linux Bash engine and Windows PowerShell 5.1 Avidemux WSL2/VMware build bootstrapper, including verified Debian Trixie provisioning, restart recovery, full logical CPU allocation, Windows/Linux interoperability, embedded Bash engine, dynamic MXE requirements, selective Qt5 and Qt6 provisioning, incremental compilation, Windows artifact export, regression testing, documentation and releases.
---
# Avidemux Build Bootstrapper engineering protocol

Use this skill for every repository task. Read `AGENTS.md` and mandatory references in full, then all relevant task references. Current source and explicit user requirements override stale descriptive baseline details; proposed enhancements are not implemented features.

## Mandatory references (all tasks)

- [Repository and contracts](references/repository-and-contracts.md): scope, host and guest contracts, targets, inputs and outputs.
- [Coding standards](references/coding-standards.md): Windows PowerShell 5.1, Bash, native process handling and payload integrity.
- [Safety and integrity](references/safety-and-integrity.md): filesystem ownership, trust, privileged operations, locking and cancellation.

## Task-specific references

- [WSL provisioning](references/wsl-provisioning.md): Windows capabilities, verified Debian import, dedicated guest ownership, reboot/resume and full CPU allocation.
- [VMware provisioning](references/vmware-provisioning.md): backend selection, verified cloud disk, CIDATA seed, guest operations, CPU/memory, ownership and recovery.
- [Windows/Linux interoperability](references/windows-linux-interop.md): native arguments, guest execution, ext4 paths, cancellation and staged export.
- [Source acquisition](references/source-acquisition.md): official standalone cloning, checkout detection, submodules and update policy.
- [Toolchain resolution](references/toolchain-resolution.md): APT alternatives, dynamic MXE requirements, selected Qt families, cache identity, coverage and codec provisioning.
- [Build and deployment](references/build-and-deployment.md): native translation tools, incremental cross-compilation, validated portable ZIP packaging and Windows export.
- [Testing and verification](references/testing-and-verification.md): AST/fixture checks, WSL provisioning matrix, real cross-builds, runtime and negative cases.
- [Lessons and regressions](references/lessons-and-regressions.md): historical Linux failures, established safeguards and WSL migration requirements.
- [Delivery and release](references/delivery-and-release.md): scope, standalone embedded asset, ZIP delivery, synchronized skills and documentation.

## Workflow

1. Inspect the selected Windows coordinator, guest protocol, exact embedded engine sources, README and upstream inputs at the revision actually selected for the build. Distinguish inherited behavior, WSL/VMware orchestration and future enhancements.
2. Define scope, host capabilities, owned guest, authorized global side effects/reboot, target selection, cancellation and cache/output ownership. Preserve both acquisition modes and all CLI contracts.
3. Resolve the backend before provisioning, reuse existing compatible WSL or VMware installation and owned Debian guest. Verify image provenance and guest identity; run as normal builder on ext4. Expose all host logical CPUs by default and pass the same effective count to the established engine; no hidden job limits or unrelated host changes.
4. Review the inherited upstream-derived MXE graph, shared fingerprint, completed family coverage, patches, auxiliary codecs, translation tools, incremental objects and packaging as one pipeline. Preserve existing caches and exported ZIPs; stage and rehash Windows output. Do not conceal failures for superficial success.
5. Test relevant positive and negative cases. Use AST and offline fixture harnesses before expensive MXE builds. Record actual Windows backend setup, Linux cross-build and Windows runtime results separately; preserve historical evidence without treating it as proof for later changes.
6. Regenerate and verify embedded payloads when their sources change. Update README and skills if contracts change; synchronize both copies and deliver only the requested changes (complete initial repository when requested). Keep code, messages and documentation English. Do not modify Git history or remote state.

## Dependency recovery

Public file transfers can switch from `curl.exe` to foreground BITS and then `Invoke-WebRequest` on recoverable network or HTTP errors. Authenticated transfers skip BITS. Cancellation and failed integrity checks do not authorize installation.

VMware Workstation requires separate interactive approval before any WinGet setup, even with `-AssumeYes`. Declining exits without installing anything. Existing VMware installations and WSL builds skip this question.

When a package requires WinGet, the script checks the client, tries to register App Installer, then uses `Microsoft.WinGet.Client` to install or repair WinGet and verifies it again. This may install the NuGet provider and the module from PowerShell Gallery for the current user. `-NoInstall` blocks these changes. Windows policies or missing AppX components can prevent setup.

Run `tests/Test-Fallbacks.ps1` offline and test setup on a disposable Windows VM.

## Windows menus and publication

Check target-independent workspace paths before the menu. Use `Read-BuildSelection` and `Read-MenuChoice` for line input with Enter, no default, `[0] Exit` and a blank line after each response. Keep configuration labels aligned. Format displayed counts with regional N0 and fractional measurements with N1. Preserve exact versions, hashes, native tool output and machine input.

Use `Get-BuildOutputPath` for Windows publication folders. The invariant local format is `yyyy∕MM∕dd HH∶mm∶ss` with U+2215 and U+2236. Use the first free name, adding ` (2)` only on collision, then ` (3)` and so on. Never overwrite previous results or include build options, random IDs or milliseconds in the folder name. Keep private staging names unique. Run `tests/Test-Consistency.ps1` and the project-specific publication tests.

Apply the timestamp when exporting to Windows through WSL or VMware. Keep the guest result marker and run ID intact for recovery.


## Cross-project consistency

Keep each script self-contained. Run `tests/Test-Consistency.ps1` locally and add `-CompareSiblings` when all six projects share a parent. Update matching functions and their callers together. Use `.staging-` for publication, `.work-` for source snapshots, `.kit-` for extracted tools and `.dl-*.part` for transfers. Keep temporary names private. Clean up only owned paths and never follow directory links.
Keep virtual machine and WSL ownership separate from the Windows source locks.

## Direct Linux builds

Publish `src/Linux/avidemux-build-bootstrapper.sh` as a standalone entry point alongside `src/Windows/avidemux-build-bootstrapper.ps1`. Build Windows x64 ZIPs on either host. Run Bash as a normal user on x86-64 Debian, Ubuntu or compatible APT/dpkg hosts. Use sudo only for missing host dependencies and authorized Ubuntu repository changes. Never install guest integration tools on a native Linux host.

Keep the standalone source, toolchain and output beside the script. Use an existing Git root when explicitly selected or when it contains the script. Default toolchain and output then sit beside that checkout. Validate short separate Linux paths before prompting. Keep Qt5, Qt6, Both and 0 to exit. Preserve --repo-dir, --base-dir, --dist-dir, --mxe-root, --target, --update-source, --no-install, --enable-universe, --jobs, --assume-yes, --no-pause and --help.

Use the same public timestamp on both hosts. Only the guest protocol sets AVIDEMUX_GUEST_RUN=1 for its private target-bearing result marker. Keep the stable private guest engine path and the legacy cache header for compatibility. Regenerate embedded payloads after editing either Bash file.

## VMware ownership and lifecycle

Provide pciBridge0 and PCIe root ports 4 through 7 for E1000e. Repair only a verified BootPending VM when powered off, unlocked and unsuspended. Reject ambiguous settings. Back up the VMX atomically and release stale NIC slots only during repair. Leave ready guests unchanged by topology repair.

Measure FreePhysicalMemory in KiB before confirmation. Target 60% of available RAM, round down to whole GiB and retain the host limits. Recalculate for eligible stopped automatic guests. Preserve explicit and legacy allocations, running guests, export-only and no-install sessions. Display RAM in GiB and zero swap as None.

Track starts by exact owned VMX. In finally request a soft stop after build, export or error for guests the session started. Check vmrun list and the VMX lock. Keep the original error if shutdown also fails. Never stop an already running guest, kill vmware-vmx, delete memory files or remove locks. Report unconfirmed shutdown.

Keep `src/Windows/avidemux-build-bootstrapper.ps1` and `src/Linux/avidemux-build-bootstrapper.sh` standalone. The Windows script embeds the Linux entry point and `tools/wsl-guest.sh`. After editing either Bash source, run `python3 tools/sync_embedded_payload.py` and verify with `--check`. Neither entry point reads the tools directory at runtime. Keep host and guest CPU counts together, followed by installed, available and allocated RAM in GiB.

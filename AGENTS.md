# Avidemux Build Bootstrapper

## Mandatory project skill

Use `avidemux-build-bootstrapper` for every repository task, including implementation, review, defect investigation, testing, refactoring, documentation and release preparation.

Select exactly one local copy:
- OpenAI Codex and compatible agents: `.agents/skills/avidemux-build-bootstrapper/SKILL.md`.
- Claude Code: `.claude/skills/avidemux-build-bootstrapper/SKILL.md`.
- Other agents: use native discovery or the `.agents/skills/` copy.

If the preferred copy is unavailable, use the identical alternative. Never load both copies. Resolve references relative to the selected skill. Report inaccessible instructions; do not claim compliance with unread material.

## Host entry points

Maintain the independent scripts under `src/Linux/` and `src/Windows/`. Direct Linux builds use the same Bash engine embedded in the PowerShell coordinator. Preserve source, cache and output contracts for each host. Prefer compatible cached tools and portable dependencies where feasible.

## Non-negotiable requirements

- Read the skill and mandatory references in full, then all relevant task references. Inspect the actual PowerShell coordinator, guest protocol, Bash engine, README and selected upstream revision before relying on descriptive baselines. Explicit user requirements take precedence over general defaults.
- Maintain a self-contained, interactive 64-bit Windows PowerShell 5.1 WSL2/VMware bootstrapper for Windows x64. Keep the published `.ps1` standalone with verified embedded engine and guest payloads; keep their readable sources and maintainer regeneration tool. Preserve standalone and existing Linux checkout modes, Qt5, Qt6 and Both targets, explicit menu selection and option 0 to exit, no implicit default selection, confirmation and all command-line contracts. Agent files, Python and tests are not Windows runtime dependencies.
- Resolve Auto/WSL/VMware before confirmation. If VirtualMachinePlatform is absent or cannot be queried, select VMware in Auto; never attempt to repair NTLite or restore removed Windows features. Reuse the selected compatible backend and dedicated verified Debian guest before provisioning. Upstream MXE devcontainer determines the baseline, not a generic mutable Store distro. Limit elevation to authorized Windows feature/install setup; root only prepares the owned guest. Never compile as root, modify unrelated WSL distributions or VMware VMs, unregister/delete compiled environments or install unrelated guest tools. Install open-vm-tools only inside the owned VMware guest; follow [VMware provisioning](.agents/skills/avidemux-build-bootstrapper/references/vmware-provisioning.md). Preserve restart plan integrity and require explicit approval for Windows restart or global WSL shutdown/configuration changes.
- The maintainer requires all available logical CPU cores by default. Compare Windows logical CPU inventory with effective guest `nproc` and reject silently restricted builds. Do not cap jobs, set affinity, overclock or change power policy. Pass the same effective count to MXE and upstream scripts; honor explicit lower `-Jobs`. Preserve unrelated `.wslconfig` keys, backups and global authorization; memory/swap overrides are explicit. Do not combine uncontrolled nested parallelism.
- Use official `mean00/avidemux2` `master` in standalone mode. Never substitute a fork or apply personal pull requests. Preserve fast-forward-only updates and local source edits. Apply only selected upstream MXE patches, not Avidemux source patches. Derive MXE revision, target, GCC plugin, package list, patches, codec refs and CMake minimums from the actual selected checkout. Do not duplicate the Bash engine's parser in PowerShell.
- Request only common and selected-family MXE packages. Preserve shared cache fingerprint, completed Qt family coverage and compatible legacy states. Preserve expensive compiled packages, downloads and incremental objects; never reset, relocate or delete an existing compiled toolchain to resolve incompatibility. For Windows builds, compile only on ext4 in the owned guest, with stable absolute source/cache paths. Validate existing tools and use separate automatic cache identities where needed.
- Preserve the path, ownership, lock and integrity contracts in the mandatory references. Use verified official downloads; do not bypass TLS or checksum checks. Prefer native curl.exe with real transfer progress; follow the shared download transport and fallback policy in `safety-and-integrity.md`. Never use the slow Windows PowerShell 5.1 web progress renderer for large downloads. Use explicit native args and sanitized guest execution, checked exit codes and cancellation scoped to the current run. Keep source, toolchain and output roots separate. Validate fresh guest artifacts and exact result identity, stage Windows export, verify SHA-256 and protect previous published distributions. Re-export a completed guest result without rebuilding.
- Use English identifiers, comments, console messages and documentation. Maintain Windows PowerShell 5.1 compatibility and Bash strict mode, safe path and argument handling, clear phase errors and console spacing. Keep payloads LF without BOM, coordinator UTF-8 BOM, regenerate verified embedded payloads on source changes. Distinguish structural checks, isolated fixtures, inherited Linux validation and actual WSL/VMware/Windows runtime tests.
- Keep README and both skill trees consistent with actual behavior and established validation evidence. Never retain temporary editing-session limitations in permanent documentation. Keep both skill copies byte-identical. Deliver requested changes as ZIP files; do not create commits, branches, tags, releases or other remote changes on behalf of the maintainer. Preserve version metadata unless requested.

## Repository layout

Maintain the standalone entry point at `src/Windows/avidemux-build-bootstrapper.ps1`. Keep `tests/` at the root and run the PowerShell tests from there. Resolve standalone defaults beside the script, including when it lives in `src/Windows/`. Keep existing checkout behavior and explicit overrides.

Keep `src/Windows/avidemux-build-bootstrapper.ps1` and `src/Linux/avidemux-build-bootstrapper.sh` standalone. The Windows script embeds the Linux entry point and `tools/wsl-guest.sh`. After editing either Bash source, run `python3 tools/sync_embedded_payload.py` and verify with `--check`. Neither entry point reads the tools directory at runtime. Keep host and guest CPU counts together, followed by installed, available and allocated RAM in GiB.

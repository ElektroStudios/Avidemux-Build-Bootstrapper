# Avidemux Build Bootstrapper

## Mandatory project skill

Use `avidemux-build-bootstrapper` for every repository task, including implementation, review, defect investigation, testing, refactoring, documentation and release preparation.

Select exactly one local copy:
- OpenAI Codex and compatible agents: `.agents/skills/avidemux-build-bootstrapper/SKILL.md`.
- Claude Code: `.claude/skills/avidemux-build-bootstrapper/SKILL.md`.
- Other agents: use native discovery or the `.agents/skills/` copy.

If the preferred copy is unavailable, use the identical alternative. Never load both copies. Resolve references relative to the selected skill. Report inaccessible instructions explicitly; do not claim compliance with unread material.

## Non-negotiable requirements

- Read the skill and mandatory references in full, then all relevant task references. Inspect the actual script, README and selected upstream revision before relying on descriptive baselines. Explicit user requirements take precedence over general defaults.
- Maintain a self-contained, interactive Bash cross-compilation bootstrapper for Windows x64 on APT-based x64 Linux. Preserve standalone and existing-checkout modes, Qt5, Qt6 and Both targets, explicit menu selection and option 0 to exit, no implicit default selection, confirmation and all command-line contracts. Agent files and tests are not runtime dependencies.
- Use the official `mean00/avidemux2` `master` branch in standalone mode. Never silently substitute a fork or apply personal pull requests. Preserve explicit fast-forward updates and local source edits. Apply only the selected upstream MXE patches, not Avidemux source patches.
- Derive MXE revision, target, GCC plugin, package list, patch set, codec refs and CMake minimums from the selected checkout. Native APT package names are a compatibility mapping, not fixed upstream toolchain versions. Reject unsupported, missing or ambiguous declarations before the affected provisioning or build step.
- Support Debian and Ubuntu by actual capabilities, not a closed list of release versions. Other compatible APT hosts are best-effort; do not claim universal compatibility. Provision only necessary host build dependencies, with installed alternatives preferred. Ubuntu repository changes must remain opt-in. Do not install guest integration software or modify unrelated system services. Use sudo only for authorized host provisioning, never for source cloning or compilation.
- Request only common and selected-family MXE packages. Never request Qt6 for a Qt5-only build or Qt5 for a Qt6-only build. Preserve the shared cache fingerprint, completed Qt family coverage and compatible legacy states. Preserve expensive MXE package caches and incremental application objects; never reset, relocate or delete an existing compiled toolchain to resolve incompatibility. Validate existing tools and use separate automatic cache identities where necessary.
- Preserve the path, ownership, lock and integrity contracts in the mandatory references. Use official upstream requirements and MXE recipe checksums; do not bypass verification. Keep separate source, toolchain and output roots, and protect previous exported distributions. Preserve all CPUs as the default and honor explicit `--jobs` without imposing hidden limits.
- Use English identifiers, comments, console messages and documentation. Use Bash strict mode, checked native exit statuses, safe argument/path handling, explicit errors and consistent console spacing. Validate fresh artifacts, required runtime files, AMD64 PE headers and output checksums. Distinguish structural checks, isolated fixtures and actual build/runtime tests.
- Keep README and both skill trees consistent with actual behavior and established validation evidence. Do not retain temporary editing-session limitations in permanent documentation. Keep both skill copies byte-identical. Deliver requested changes as ZIP files; do not create commits, branches, tags, releases or other remote changes on behalf of the maintainer. Preserve version metadata unless a version change is requested.

# Repository instructions

Use the `avidemux-build-bootstrapper` skill in `.agents/skills/avidemux-build-bootstrapper/SKILL.md` for all changes. Read the relevant linked references before implementation. This repository maintains a standalone Bash cross-compilation bootstrapper, not Avidemux itself.

- The official standalone upstream is `mean00/avidemux2`, branch `master`. Never silently substitute a fork or apply personal pull requests. Preserve existing-checkout mode and explicit fast-forward updates.
- Derive MXE revision, target, GCC plugin, package list, patch set, codec refs and CMake minimums from the selected source. Native APT package names are a compatibility mapping, not a reason to hardcode upstream versions. Fail on unsupported formats.
- Support Debian and Ubuntu by capability, not a closed list of release versions. Other compatible APT hosts are best-effort; do not claim untested systems are supported.
- Provision only dependencies required by the selected target. In particular, never request Qt6 for a Qt5-only build or Qt5 for a Qt6-only build. Preserve the shared cache fingerprint and track completed Qt family coverage; retain legacy compatible caches.
- Preserve expensive MXE package caches and incremental object directories. Never reset, move, or delete an existing compiled toolchain to resolve incompatibility. Validate existing tools and use separate cache identities where necessary.
- Keep host provisioning limited to build dependencies. Ubuntu repository changes must remain opt-in. Do not install guest integration software or modify unrelated system services. Never use sudo for source cloning or compilation. Preserve explicit target selection, option 0 to exit, no implicit default selection, and all CPUs by default.
- Write English identifiers, comments, console messages and documentation. Use Bash strict mode, checked native exit statuses, safe path handling and clear console spacing.
- Update README and both skill copies with functional changes. Do not claim end-to-end Linux or Windows testing unless actually performed. Deliver requested changes as ZIP files; do not create commits, branches, tags or releases on behalf of the maintainer.

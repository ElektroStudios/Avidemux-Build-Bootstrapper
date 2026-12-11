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

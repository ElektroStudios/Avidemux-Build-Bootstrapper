---
name: avidemux-build-bootstrapper
description: Maintain and review the standalone Bash Avidemux Windows x64 cross-compilation bootstrapper for APT-based Linux, including dynamic MXE requirements, selective Qt5 and Qt6 provisioning, official Git source acquisition, upstream patches, reusable toolchains and incremental builds, portable ZIP packaging, regression testing, documentation and releases.
---
# Avidemux Build Bootstrapper engineering protocol

Use this skill for every repository task. Read `AGENTS.md` and the mandatory references in full before editing and consult every relevant task reference. The current source and explicit user requirements override stale descriptive baseline details; proposed enhancements are not implemented features.

## Mandatory references (all tasks)

- [Repository and contracts](references/repository-and-contracts.md): scope, host capabilities, build targets, inputs and outputs.
- [Coding standards](references/coding-standards.md): Bash strict mode, defensive programming and process semantics.
- [Safety and integrity](references/safety-and-integrity.md): filesystem ownership, trust, privileged operations and locking.

## Task-specific references

- [Source acquisition](references/source-acquisition.md): standalone cloning, checkout detection, submodules and update policy.
- [Toolchain resolution](references/toolchain-resolution.md): APT alternatives, dynamic MXE requirements, selected Qt families, cache identity, coverage and codec provisioning.
- [Build and deployment](references/build-and-deployment.md): native translation tools, incremental cross-compilation and validated portable ZIP packaging.
- [Testing and verification](references/testing-and-verification.md): offline regression fixtures, real Linux builds, Windows runtime checks and negative cases.
- [Lessons and regressions](references/lessons-and-regressions.md): historical failures, established safeguards and observed validation.
- [Delivery and release](references/delivery-and-release.md): scope, ZIP delivery, synchronized skills and documentation.

## Workflow

1. Inspect the supplied checkout, script, README and upstream inputs at the revision actually selected for the build. Distinguish implemented behavior, engineering requirements and future enhancements.
2. Define scope, host capabilities, target selection, authorized side effects, failure/cancellation semantics and cache/output ownership. Preserve both acquisition modes and all CLI contracts.
3. Extract declared upstream requirements as data, not executable configuration. Prefer compatible installed host tools and reusable MXE caches; select only the necessary dependencies. Fail closed on incompatible or unsupported requirements.
4. Review the selected package graph, shared fingerprint, completed family coverage, upstream patches, auxiliary codecs, native translation tools, application build objects and packaging as one pipeline. Preserve existing caches and exported ZIPs; never hide failures to obtain superficial success.
5. Test relevant positive and negative cases. Use the offline fixture harness before expensive MXE builds. Record actual Linux build and Windows runtime results separately; preserve established historical evidence without treating it as proof for later changes.
6. Update documentation and skills if contracts change; synchronize both copies and deliver only the requested changes. Keep code, messages and documentation in English. Do not modify Git history or remote state.

# Testing and verification

Separate static inspection, parser and fixture tests, mocked integrations, observed Linux cross-builds and Windows runtime testing. Development testing on Debian 13 (Trixie) and Ubuntu 26.04 LTS is established by the maintainer. Treat historical results as evidence for the tested configuration, not as proof that subsequent changes pass. Record the environment, selected source revision, target, commands and actual outcomes for affected checks.

## Static and isolated fixtures

Run syntax checks and the repository's fast, offline regression harness:

```bash
bash -n bootstrap_and_build_interactive.sh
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

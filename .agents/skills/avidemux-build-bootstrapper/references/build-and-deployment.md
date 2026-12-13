# Build and deployment

Use the supported upstream Makefile-based Qt5 and Qt6 MXE cross-build scripts, not a duplicated CMake build graph. Select the Windows x64 target. Use independent Qt-specific build object directories outside source, with --rebuild to retain compatible objects. Native Qt lrelease must be the correct major and generate a nonempty translation file; provide stable QTDIR/bin/lrelease adapter when required. Never run Windows Qt tools on Linux in place of native tools.

Default all CPUs; pass explicit JOBS to MXE and use a process-scoped nproc adapter for upstream argument-free calls. Do not silently cap jobs or set CPU affinity. --jobs is a requested compiler parallelism count, not a hard memory/CPU limit.

Upstream recreates generated MXE usr/<target>/out/avidemux. Do not promise this working prefix is preserved; exported ZIPs are preserved. For Both, copy/validate each Qt artifact before the next build overwrites the working prefix. Require a fresh ZIP produced by the selected run, verify CRCs, nonempty essential runtime files and AMD64 PE headers, generate SHA256SUMS.txt and build-info.txt, and move staging to a new timestamped output only after success. No release publishing or signing.

Use the same artifact acceptance criteria for Qt5 and Qt6. Separate automated structural checks from functional Windows testing; consult [Testing and verification](testing-and-verification.md) for the applicable build and runtime regression cases.

In the Windows project, run this inherited pipeline under `builder` with explicit arguments from the Windows coordinator. Keep guest source/cache stable and output isolated by run ID; record completed result only after the actual engine returns zero. Retain validated guest output after export failures. Windows copies through the WSL UNC bridge or VMware guest file operations, checks the exact Qt families and SHA-256 hashes, and publishes only a validated staged directory; see [Windows/Linux interoperability](windows-linux-interop.md).

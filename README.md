![Avidemux](./images/banner.png)

# Avidemux Interactive Build Bootstrapper

## Overview

This repository provides `bootstrap_and_build_interactive.sh`, a standalone, interactive Bash script designed to automate the entire [Avidemux](https://github.com/mean00/avidemux2) cross-compilation process for 64-bit Windows from APT-based Linux, from obtaining the source code, preparing the build environment and installing missing dependencies to building the MXE toolchain, compiling the application and generating validated portable ZIP distributions.

You can download and run the script on its own: it automatically clones the official Avidemux `master` branch if no local source checkout is available beside it. Alternatively, place it in an existing Avidemux repository root or specify `--repo-dir` to build that particular checkout.

It follows the upstream [MXE setup script](https://github.com/mean00/avidemux2/blob/master/mxe/mxe-setup.sh) and delegates application compilation and packaging to the official [`bootStrapCrossMingwQt5_mxe.sh`](https://github.com/mean00/avidemux2/blob/master/bootStrapCrossMingwQt5_mxe.sh) and [`bootStrapCrossMingwQt6_mxe.sh`](https://github.com/mean00/avidemux2/blob/master/bootStrapCrossMingwQt6_mxe.sh) scripts.

## Motivation

I wanted to build Avidemux for Windows from the latest commits without having to wait for another official release or manually reconstruct its extensive cross-compilation environment each time.

Rather than manually installing Linux build dependencies, preparing MXE, building Qt and multimedia libraries and running the individual build commands, this script automates the process while retaining completed toolchain packages and previous distributions.

The initial MXE build can take several hours. Reusing the same compatible toolchain and incremental application build directories is therefore a primary design goal.

See also my other [Build Bootstrapper projects](https://github.com/ElektroStudios?tab=repositories&q=Bootstrapper) for a similar approach to build automation.

## Screenshots

<p align="center">
  <img src="./screenshots/01.png" width="48%" alt="01" />
  <img src="./screenshots/02.png" width="48%" alt="02" />
</p>

<p align="center">
  <img src="./screenshots/03.png" width="48%" alt="03" />
  <img src="./screenshots/04.png" width="48%" alt="04" />
</p>

## Features

### Automatic source acquisition

- **Standalone mode:** Clones the official `https://github.com/mean00/avidemux2.git` repository at the `master` branch into an `avidemux2` subdirectory alongside the script, retaining Git history, tags and submodules.
- **Existing checkout mode:** Builds the source beside the script or specified with `--repo-dir`, without updating it or changing its branch. Initialize its translation submodule before building. Local changes are not discarded.
- **Explicit source updates:** Reuses the standalone checkout by default, verifying the repository root, origin and branch. `--update-source` fetches and fast-forwards a clean checkout without resetting, discarding changes or switching branches.

No personal fork, pull request or Avidemux source patch is applied by the bootstrapper. Required upstream patches are applied to MXE, not to Avidemux.

### Interactive build configuration

| Target | Output |
| --- | --- |
| Qt5 | Windows x64 portable ZIP using Qt5. |
| Qt6 | Windows x64 portable ZIP using Qt6. |
| Both | Both portable ZIP distributions. |

- Requires explicit selection; pressing Enter alone does not select a target. Select `0` to exit.
- Displays configuration and requests Y/N confirmation before provisioning tools or acquiring source.
- Supports explicit `--target`, `--assume-yes` and `--no-pause` for automation.
- Defaults to all available CPUs; `--jobs` allows an explicit lower job count for memory-constrained environments. It controls MXE's `JOBS` and the upstream scripts' argument-free `nproc` calls; it is not a CPU affinity or memory limit.

### Automatic dependency detection and installation

| Dependency | Resolution |
| --- | --- |
| APT / dpkg | Detects package availability and installed status without restricting the host to specific Debian or Ubuntu release numbers. Installs only missing required packages. |
| Git | Installs the distribution package if missing; used for source and submodule acquisition. |
| Native build tools | Resolves the curated host package groups through APT, preferring installed alternatives. Includes GNU compiler and build tools, Python, CMake, NASM, Ninja and MXE prerequisites. |
| CMake | Reads the minimum version from the selected checkout's four main CMake projects and validates the native executable before MXE compilation. |
| Native Qt translation tools | Installs Qt5 translation tools when needed. For Qt6, probes the MXE native Qt6 tools or compatible system Qt6 tools. Tests actual translation generation. |
| MXE | Reads the last-known-good Git revision, target, GCC plugin, package list and active patches from the upstream MXE configuration. Requests common packages and only the selected Qt family, using MXE's own dependency graph and download checksums. |
| GCC, Binutils, Qt and multimedia libraries | Resolved through the selected MXE revision, GCC plugin, package recipes and upstream patches rather than duplicated version constants. |
| libaom | Resolves the upstream tag, invokes the upstream build helper and checks the installed pkg-config version. |
| NVENC headers | Resolves the upstream Git ref and installs headers using the official nv-codec-headers Makefile. A branch ref is not an immutable commit pin. |

Native package names and alternatives form a compatibility mapping, not fixed toolchain version requirements. Host package availability varies by distribution and configured repositories. APT candidate checks read complete, uncolored policy output and distinguish unavailable packages from failed queries. Ubuntu's `universe` repository can be enabled explicitly with `--enable-universe`; APT sources are not changed by default.

### Dynamic dependency resolution

The supported upstream requirement sources include:

```text
avidemux2/
├── mxe/
│   ├── mxe-last-known-good
│   ├── mxe-setup.sh
│   ├── install-libaom.bash
│   └── *.patch
├── avidemux_core/CMakeLists.txt
├── avidemux/qt4/CMakeLists.txt
├── avidemux/cli/CMakeLists.txt
├── avidemux_plugins/CMakeLists.txt
├── bootStrapCrossMingwQt5_mxe.sh
└── bootStrapCrossMingwQt6_mxe.sh
```

The bootstrapper recognizes literal requirement declarations in the current upstream layout and fails on unsupported or ambiguous declarations. It does not evaluate arbitrary shell expressions to resolve versions. MXE package versions and download checksums remain the responsibility of MXE's recipes. The complete upstream MXE package list is read for cache identity and filtered before invoking Make. Only common packages and the selected Qt family are requested. MXE resolves their transitive dependencies. Unknown Qt package naming schemes fail explicitly rather than silently requesting an unselected Qt family.

| Target | Requested Qt-specific MXE packages (current upstream) |
| --- | --- |
| Qt5 | `qttools`, `qtwinextras` |
| Qt6 | `qt6-qttools` |
| Both | `qttools`, `qtwinextras`, `qt6-qttools` |

All targets share the same compatible MXE cache. Switching from one Qt family to another builds only missing or outdated packages in the selected dependency graph; previously compiled packages are retained. The target selection does not change the cache fingerprint.

### Automated compilation and application deployment

- Builds the selected subset of the upstream MXE package set for `x86_64-w64-mingw32.shared`, using the declared GCC plugin and active patches.
- Compiles libaom and installs NVENC headers when provisioning is necessary.
- Uses separate application build directories for Qt5 and Qt6, outside the source checkout, and delegates compilation and ZIP packaging to the corresponding upstream scripts.
- Checks for newly generated ZIPs, validates ZIP integrity, checks key runtime DLLs and verifies AMD64 PE headers in the main executable and selected DLLs.
- Creates a timestamped output directory only after all selected outputs pass validation, with `build-info.txt` and `SHA256SUMS.txt`.

### Reliability and minimal side effects

- Preserves MXE package downloads, compiled packages and application build objects. Normal reruns invoke MXE's incremental Makefile rather than rebuilding the entire toolchain unconditionally.
- Uses a versioned MXE cache identity derived from upstream requirements, patch hashes, the libaom helper and host identity. Changed requirements select a separate automatic cache; previous toolchains remain intact.
- Supports an existing MXE checkout via `--mxe-root`, checking its origin, exact revision and tracked patch differences before use. An older compatible toolchain without recorded state can be adopted in place; the auxiliary codecs are provisioned again once to establish state.
- Stores build logs and recent upstream compiler logs under the toolchain directory.
- Uses exclusive locks for the current user's bootstrapper runs, source, cache and MXE root. Does not reset source changes or delete previous exported distributions.
- Supports `--no-install` to prevent host package installation and MXE/codec provisioning. Requires recorded compatible state covering every selected Qt family and installed tools. It is not an offline guarantee for Git or application build operations.
- Uses `sudo` only for requested host package/repository configuration. Source acquisition and compilation run as the normal user.

#### Generated toolchain state

- `mxe/.avidemux-bootstrapper-state`: records the host/requirement fingerprint and completed Qt family coverage of a provisioning run. Legacy records without a coverage line are recognized as full-package provisioning (both families), subject to the existing compatibility and selected-file checks. New records merge completed family coverage without changing the fingerprint. Deleting it does not delete compiled packages; the next normal build revalidates MXE and provisions auxiliary codecs again.
- `mxe/.avidemux-bootstrapper-codecs.sha256`: records SHA-256 hashes of selected libaom and NVENC metadata/header files. Missing or invalid hashes cause auxiliary codec provisioning on a normal run. Neither file belongs in the source repository.

These records do not constitute a full integrity verification of the entire MXE installation. Existing compiled packages are trusted and reused through MXE's normal dependency mechanism.

### Optional command-line parameters

| Parameter&emsp;&emsp;&emsp;&emsp;&emsp;&emsp;&emsp;&emsp; | Description |
| --- | --- |
| `--repo-dir <path>` | Build an existing Avidemux checkout. |
| `--dist-dir <path>` | Parent directory for timestamped output folders. Defaults to `avidemux-build` beside the source. |
| `--base-dir <path>` | Reusable toolchain, build objects and log directory. Defaults to `avidemux-toolchain` beside the source. |
| `--mxe-root <path>` | Reuse an existing compatible MXE Git checkout in place. |
| `--target <name>` | Qt5, Qt6 or Both. Omit for interactive selection. |
| `--update-source` | Fast-forward the clean official standalone checkout. |
| `--no-install` | Disable host and toolchain provisioning; not an offline guarantee. |
| `--enable-universe` | Allow enabling Ubuntu's `universe` repository if needed. Disabled by default. |
| `--jobs <number>` | Set the parallel job count. Defaults to available CPUs. |
| `--assume-yes` | Skip confirmation; requires `--target`. |
| `--no-pause` | Skip the final pause. |
| `--help` | Display command-line help. |

## Requirements

- Linux (x64), with Bash, APT and dpkg. Debian and Ubuntu are the primary supported distributions. Other APT-based distributions may also work, provided that the required packages and upstream toolchain are compatible. No specific distribution version is enforced.
- Run as a normal user. Administrative privileges via `sudo` are needed only to provision missing host packages or enable explicitly requested package repositories. On a minimal Debian installation without sudo, an administrator must install it and grant the user access first.
- A writable workspace with short paths without spaces or shell metacharacters, and sufficient disk space for the MXE toolchain, source, package downloads, object files and ZIPs.
- Internet access for the initial source checkout, missing packages and uncached upstream dependencies.
- Sufficient RAM for the selected number of compiler jobs. Reduce `--jobs` if compilation exhausts memory.

## Usage

### Option 1 — Run the standalone script (recommended)

1. Download [`bootstrap_and_build_interactive.sh`](bootstrap_and_build_interactive.sh), or download this repository as a ZIP and extract it.
2. Save it to a writable folder such as `~/Avidemux-Build-Bootstrapper`.
3. Open a terminal in that folder and run:

```bash
bash ./bootstrap_and_build_interactive.sh
```

Select the desired target and confirm the configuration. The initial MXE build may take hours; select only the Qt family you need to avoid building the other family. Subsequent builds reuse compatible completed packages.

The resulting directory structure will be similar to:

```text
Avidemux-Build-Bootstrapper/
├── bootstrap_and_build_interactive.sh
├── avidemux2/
│   ├── .git/
│   ├── avidemux/
│   ├── avidemux_core/
│   ├── avidemux_plugins/
│   └── mxe/
├── avidemux-toolchain/
│   ├── mxe-<fingerprint>/
│   │   └── mxe/
│   │       ├── pkg/
│   │       ├── usr/
│   │       └── log/
│   ├── aux-<fingerprint>/
│   ├── objects/
│   └── logs/
└── avidemux-build/
    └── <timestamp>-Both/
        ├── avidemux_r<timestamp>_win64Qt5.zip
        ├── avidemux_r<timestamp>_win64Qt6.zip
        ├── build-info.txt
        └── SHA256SUMS.txt
```

### Build a newer revision later

```bash
bash ./bootstrap_and_build_interactive.sh --update-source
```

Updates are fast-forward-only and require a clean official standalone checkout. The default behavior is to reuse the existing source revision.

### Option 2 — Build an existing Avidemux checkout

```bash
bash ./bootstrap_and_build_interactive.sh --repo-dir "$HOME/Documents/GitHub/avidemux2"
```

The checkout is built as-is, including the selected branch and local edits. Initialize the translations submodule separately if necessary. Build objects and output directories default to sibling locations rather than the checkout itself.

### Reuse an existing MXE toolchain

```bash
bash ./bootstrap_and_build_interactive.sh --target Qt5 \
    --mxe-root "$HOME/avidemux-build/toolchain/mxe"
```

This path matches the earlier personal build scripts. Do not move an already compiled MXE installation: compiled tools and build metadata can contain absolute paths. If its revision or patches differ, the script stops without resetting it. Use a new automatic cache when requirements are incompatible.

### Unattended build with an existing toolchain

```bash
bash ./bootstrap_and_build_interactive.sh --target Qt5 --no-install --assume-yes --no-pause
```

### Limit parallel jobs

```bash
bash ./bootstrap_and_build_interactive.sh --target Qt5 --jobs 4
```

### Enable Ubuntu's universe repository if needed

```bash
bash ./bootstrap_and_build_interactive.sh --enable-universe
```

## AI Agent Support

This repository includes project-specific instructions and skills for AI-assisted development, code review, maintenance, documentation and testing.

- [`AGENTS.md`](AGENTS.md): shared engineering instructions and mandatory project skill for Codex and compatible agents.
- [`CLAUDE.md`](CLAUDE.md): Claude Code entry point for the same shared instructions.
- [`.agents/skills/avidemux-build-bootstrapper/`](.agents/skills/avidemux-build-bootstrapper/): project skill and technical references for Codex and compatible agents.
- [`.claude/skills/avidemux-build-bootstrapper/`](.claude/skills/avidemux-build-bootstrapper/): synchronized equivalent skill for Claude Code.

The guidance covers Bash and APT-based Linux compatibility, source acquisition, dynamic MXE toolchain resolution, selective Qt5 and Qt6 dependency provisioning, upstream patch management, incremental compilation, toolchain and cache reuse, cache and download integrity, Windows cross-compilation, portable distribution packaging, regression verification, and release preparation.

Future toolchain design requirements are distinguished from implemented features. Both skill copies must be kept synchronized.

These files are for contributors and AI agents only. They are not required to run the standalone build script and do not introduce additional runtime dependencies.

## Testing & Known Limitations

Run the fast, offline target-selection and cache-coverage regression tests without installing tools or compiling MXE:

```bash
bash tests/test-mxe-target-selection.sh
```

- **Host compatibility:** The bootstrapper has been tested on Debian 13 (Trixie) and Ubuntu 26.04 LTS. Other APT-based distributions may also work, provided that the required packages and upstream toolchain are compatible. No specific distribution version is enforced.
- **Qt6:** The Qt6 target uses the official upstream Makefile-based Qt6 compilation and packaging script.
- **Scope:** Produces portable Windows x64 ZIPs, not Linux binaries, ARM64/x86 builds or Windows installers.
- **Upstream changes:** Literal parsers and supported build layouts may require updates when upstream changes. MXE's own compiler compatibility, dependencies and package recipes can limit the host versions that work.
- **Toolchain integrity:** MXE validates its package downloads through its recipes. Git revisions, patch differences and selected auxiliary files are checked; existing cached binaries are not individually rehashed. Branch-based dependencies such as NVENC are not independently pinned to immutable commits by upstream.
- **Caching:** A new fingerprint may require a new toolchain build. Legacy MXE reuse requires a matching revision and patches. Upstream rebuilds the generated `usr/<target>/out/avidemux` installation prefix on each selected build; previous exported ZIPs remain intact. MXE and object directories can be large.
- **Concurrency:** Upstream uses fixed compiler log paths in `/tmp`; the script serializes bootstrapper runs for one user. Concurrent manual builds or builds by different users are not supported.
- **Validation:** The bootstrapper validates ZIP integrity, checks key runtime files and verifies AMD64 PE headers in the main executable and selected DLLs. Generated distributions are accompanied by `build-info.txt` and `SHA256SUMS.txt`. For distribution, verify application launch, plug-ins and representative codecs on Windows separately from these automated structural checks.
- **Network access:** `--no-install` is not a network sandbox. Normal Git acquisition and upstream builds may still access the network.

Further testing and contributions are welcome.

## Disclaimer

This is an independent community tool created to provide an optional, convenient way to cross-compile Avidemux for Windows locally. It is not officially affiliated with, endorsed by, or maintained by the Avidemux project. Avidemux, MXE and their third-party dependencies remain the property of their respective authors and are subject to their own licenses.

The script is provided as-is. Review it and the selected source revision before running it, particularly when allowing automatic software installation. Any redistribution of compiled Avidemux binaries must comply with applicable upstream and third-party license terms.

## License

This project is licensed under the **MIT License** (`MIT`). See the [LICENSE](LICENSE) file for details.

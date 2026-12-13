![Avidemux](images/banner.png)

# Avidemux Build Bootstrapper

## Overview

This repository provides two standalone, interactive scripts to build portable Windows x64 editions of [Avidemux](https://github.com/mean00/avidemux2) from the official source code.

| Host OS | Script&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp; | Build Environment |
|---|---|---|
| **Windows** | [`avidemux-build-bootstrapper.ps1`](src/Windows/avidemux-build-bootstrapper.ps1) | Dedicated Debian 13 guest via WSL2 or VMware Workstation. |
| **Linux** | [`avidemux-build-bootstrapper.sh`](src/Linux/avidemux-build-bootstrapper.sh) | Native execution on Debian, Ubuntu, and compatible APT-based distros. |

Both scripts inspect the build requirements for the selected Avidemux revision, set up the MXE cross-compiler, and run the upstream packaging scripts automatically.

> [!NOTE]
> You only need the script that matches your host operating system.
> 
## Motivation

I wanted to build the latest Avidemux commits for Windows without having to set up a Linux VM by hand or reconstruct the MXE toolchain for every build.

My goal is a convenient and repeatable build experience: select the desired distribution, let the script handle the necessary setup and compilation, and obtain the resulting executables without manually installing the build tools.

The first build can take several hours. Both scripts use all available logical processors by default and reuse compatible downloads, compiled packages and application build files on subsequent runs.

See also my other [Build Bootstrapper projects](https://github.com/ElektroStudios?tab=repositories&q=Bootstrapper&type=public&sort=name) for a similar approach to Windows build automation.

## Screenshots

_These screenshots may show an earlier version of the script._

### Windows

<p>
  <img src="images/screenshot_windows_01.png" width="48%" alt="Windows 01" />
  <img src="images/screenshot_windows_02.png" width="48%" alt="Windows 02" />
</p>

### Ubuntu

<p>
  <img src="images/screenshot_ubuntu_01.png" width="48%" alt="Ubuntu 01" />
  <img src="images/screenshot_ubuntu_02.png" width="48%" alt="Ubuntu 02" />
</p>
<p>
  <img src="images/screenshot_ubuntu_03.png" width="48%" alt="Ubuntu 03" />
  <img src="images/screenshot_ubuntu_04.png" width="48%" alt="Ubuntu 04" />
</p>

### Debian
<p>
  <img src="images/screenshot_debian_01.png" width="98%" alt="Debian 01" />
</p>

## Build targets

| # | Target | Output |
|---|---|---|
| 1 | `Qt5` | Portable ZIP with Qt 5 |
| 2 | `Qt6` | Portable ZIP with Qt 6 |
| 3 | `Both` | One ZIP for each Qt version |

## Requirements

### Common
- **Network:** Internet access for downloading uncached dependencies.
- **Storage:** Sufficient free disk space for source code, compiler cache, and build artifacts.

### Windows
- **OS:** Windows 10 (version 2004 or later) or Windows 11.
- **Shell:** 64-bit Windows PowerShell 5.1.
- **Virtualization:** Hardware virtualization enabled (nested virtualization is required if running inside a Windows VM).
- **Storage:** Local NTFS drive for the guest environment.

### Linux
- **Architecture & Tools:** x86-64 Linux with `bash`, `apt`, and `dpkg`.
- **Permissions:** Regular user account with `sudo` privileges for package installation.
- **Paths:** Short Linux paths without spaces or shell metacharacters.

## Automatic setup

On Windows, the script selects WSL2 or VMware Workstation and provisions a dedicated Debian guest. It can install missing components. Windows feature changes can require administrator approval and a restart. VMware installation always requires separate confirmation.

The VMware disk grows as needed up to 50 GB by default. Automatic memory allocation targets 60% of currently available host RAM, rounded down to whole GiB.

On Linux, the script checks installed tools and uses APT to install missing packages. Both entry points prepare only the MXE packages needed for the selected targets.

## Usage

Download the script for your system and open a terminal in its folder. If you cloned this repository, use `src/Windows/` or `src/Linux/`.

### Windows

[Download the PowerShell script](https://raw.githubusercontent.com/ElektroStudios/Avidemux-Build-Bootstrapper/main/src/Windows/avidemux-build-bootstrapper.ps1)

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\avidemux-build-bootstrapper.ps1"
```

### Linux

[Download the Bash script](https://raw.githubusercontent.com/ElektroStudios/Avidemux-Build-Bootstrapper/main/src/Linux/avidemux-build-bootstrapper.sh)

```bash
bash ./avidemux-build-bootstrapper.sh
```

Enter a target number and press **Enter**. Review the configuration and confirm with **Y** or cancel with **N**. Select **0** to exit the menu.

By default, each standalone build publishes its ZIP files, checksums and build report in a new dated folder under `avidemux-build/` beside the script. Windows keeps guest data under `%LOCALAPPDATA%\Avidemux-Build-Bootstrapper\environment`. Linux keeps `avidemux2/` and `avidemux-toolchain/` beside the output directory.

### Command-line options

| Windows&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp; | Linux&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp; | Purpose |
|---|---|---|
| `-Target Qt6` | `--target Qt6` | Select Qt5, Qt6 or Both directly. |
| `-Jobs 8` | `--jobs 8` | Limit compiler parallelism. |
| `-UpdateSource` | `--update-source` | Fast-forward a clean managed checkout. |
| `-RepoDir` | `--repo-dir` | Build an existing Linux checkout as-is. On Windows the path is inside the guest. |
| `-MxeRoot` | `--mxe-root` | Reuse a compatible Linux MXE checkout. |
| `-DistDir` | `--dist-dir` | Change the output directory. |
| `-NoInstall` | `--no-install` | Skip provisioning. Git and build tools can still access the network. |
| `-Help` | `--help` | Show all options. |

On Linux, placing the script in the root of an existing Avidemux checkout also selects that checkout. By default, its output and toolchain directories are siblings of the checkout.

For an existing Windows guest, pass its original environment directory with `-BaseDir` to reuse it in place.

### Examples

```powershell
# Build both editions in VMware with 12 GiB of RAM
.\avidemux-build-bootstrapper.ps1 -Backend VMware -Target Both -MemoryGB 12

# Retry a WSL export using the run ID printed during the build
$runId = Read-Host "Run ID"
.\avidemux-build-bootstrapper.ps1 -Backend WSL -ExportRun $runId
```

```bash
# Build Qt 6 from an existing Linux checkout
bash ./avidemux-build-bootstrapper.sh --repo-dir ~/avidemux2 --target Qt6
```

## Known Limitations

- **Packaging** — Both scripts produce portable Windows x64 ZIPs only.
- **WSL2** — Memory and swap changes are global. An approved WSL shutdown stops all running distributions.
- **VMware** — Disk capacity and guest swap are set at creation. The script cannot resize an existing disk or change its swap allocation.

## AI Agent Support

Contributors can use [AGENTS.md](AGENTS.md) or [CLAUDE.md](CLAUDE.md) for project guidance and [tests/](tests/) for regression checks. These files are optional when running the standalone script.

The [tools](tools/) directory contains the guest script embedded in the PowerShell download and the utility that refreshes it. Neither bootstrapper reads files from `tools/` at runtime.

## Disclaimer

**The scripts are provided as-is. Use them at your own risk.** Review the script before approving system changes. Only build source revisions you trust.

This independent project is unaffiliated with the Avidemux developers. Redistribution of compiled binaries is subject to the applicable upstream and third-party licenses.

## License

This project is licensed under the **MIT License** (`MIT`). See the [LICENSE](LICENSE) file for details.

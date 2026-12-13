#!/usr/bin/env bash
# Version: 1.1
# Copyright 2026 ElektroStudios
# SPDX-License-Identifier: MIT
# Cross-compile the official Avidemux source for Windows x64 on APT-based Linux.
set -Eeuo pipefail
export LC_ALL=C

UPSTREAM=https://github.com/mean00/avidemux2.git
MXE_ORIGIN=https://github.com/mxe/mxe.git
WINDOWS_TARGET=x86_64-w64-mingw32.shared
STAGE='Initial checks'
LOG='' RUN_DIR='' OUTPUT_STAGE='' CLONE_STAGE='' MXE_STAGE=''
NO_PAUSE=false CANCELLED=false

MENU_GAP_WRITTEN=false
step() {
    STAGE=$*
    if [[ $MENU_GAP_WRITTEN == false ]]; then printf '\n'; fi
    MENU_GAP_WRITTEN=false
    printf '=== %s ===\n' "$STAGE"
}
read_choice() {
    read -r -p "$1" choice || die 'Input closed.'
    printf '\n'
    MENU_GAP_WRITTEN=true
}
die() { printf '\nERROR [%s]: %s\n' "$STAGE" "$*" >&2; exit 1; }
usage() {
    cat <<'HELP'
Avidemux Build Bootstrapper (Bash engine 1.0)
Usage: bash avidemux-build-bootstrapper.sh [options]

  --repo-dir <path>     Build an existing Avidemux checkout as-is.
  --base-dir <path>     Reusable toolchain, build objects and log directory.
  --dist-dir <path>     Parent directory for timestamped distributions.
  --mxe-root <path>     Reuse an existing compatible MXE Git checkout in place.
  --target <name>       Qt5, Qt6 or Both; omit for interactive selection.
  --update-source       Fast-forward the clean official standalone checkout.
  --no-install          Do not provision APT packages or the MXE toolchain.
  --enable-universe     Allow enabling Ubuntu's universe repository if needed.
  --jobs <number>       Parallel compiler jobs (default: all available CPUs).
  --assume-yes          Skip confirmation; requires an explicit --target.
  --no-pause            Do not wait for Enter on exit.
  --help                Show this help and exit.

APT-based x86-64 Linux; run as a normal user. sudo is used only for host setup.
--no-install is not an offline guarantee for Git or upstream build operations.
HELP
}
cleanup() {
    local rc=$? path
    trap - EXIT
    for path in "$CLONE_STAGE" "$MXE_STAGE" "$OUTPUT_STAGE" "$RUN_DIR"; do
        if [[ -n $path && -d $path ]]; then rm -rf -- "$path" || printf 'WARNING: Could not remove %s\n' "$path" >&2; fi
    done
    if [[ $NO_PAUSE == false && $CANCELLED == false && -t 0 ]]; then read -r -p 'Press Enter to exit...' _ || :; fi
    exit "$rc"
}
on_error() {
    local rc=$1 line=$2 command=$3 f
    trap - ERR
    printf '\nERROR [%s] (exit %s, line %s): %s\nLog: %s\n' "$STAGE" "$rc" "$line" "$command" "$LOG" >&2
    if [[ $STAGE == 'Build Avidemux '* && -n $RUN_DIR ]]; then
        for f in /tmp/logbuildMingw*; do
            if [[ -f $f && ! -L $f && -O $f && $f -nt $RUN_DIR/build-start ]]; then
                tail -n 50 -- "$f" >&2; cp -- "$f" "$LOG.${f##*/}" || :
            fi
        done
    fi
    printf 'Completed MXE packages and Avidemux build objects are retained.\n' >&2
    exit "$rc"
}
publication_path() {
    local base="$1/$(date '+%Y∕%m∕%d %H∶%M∶%S')" dest n=1
    dest=$base
    while [[ -e $dest || -L $dest ]]; do
        (( ++n ))
        dest="$base ($n)"
    done
    printf '%s\n' "$dest"
}
source_layout() { [[ -f $1/bootStrapCrossMingwQt5_mxe.sh && -d $1/avidemux_core && -f $1/mxe/mxe-setup.sh ]]; }
canonical() { realpath -m -- "$1"; }
within() { [[ $1 == "$2" || $1 == "$2/"* ]]; }
separate() { if within "$1" "$2" || within "$2" "$1"; then die "Paths must be separate: $1 and $2"; fi; }
safe_path() { [[ $1 != / && $1 =~ ^/[a-zA-Z0-9_./+@-]+$ ]] || die "Unsupported path (use a short path without spaces or shell metacharacters): $1"; }
installed() { [[ $(dpkg-query -W -f='${db:Status-Status}' "$1" 2>/dev/null || :) == installed ]]; }
# Read the entire policy output before matching. An early-exiting grep can
# close the pipe and make apt-cache fail with SIGPIPE under pipefail.
available() {
    local policy line candidate
    if ! policy=$(LC_ALL=C LANGUAGE=C apt-cache -o APT::Color=0 policy "$1"); then
        die "APT policy query failed for $1. Check the APT diagnostics above."
    fi
    [[ -n $policy ]] || return 1
    while IFS= read -r line; do
        if [[ $line =~ ^[[:space:]]*Candidate:[[:space:]]+([^[:space:]]+)[[:space:]]*$ ]]; then
            candidate=${BASH_REMATCH[1]}
            if [[ $candidate == '(none)' ]]; then return 1; fi
            return 0
        fi
    done <<< "$policy"
    die "Unexpected APT policy output for $1: $policy"
}
# Select an installed alternative first, then an installable APT candidate.
resolve_packages() {
    local group p selected; local -a alternatives
    MISSING=() UNAVAILABLE=()
    for group in "$@"; do
        IFS='|' read -r -a alternatives <<< "$group"
        selected=''
        for p in "${alternatives[@]}"; do if installed "$p"; then selected=$p; break; fi; done
        [[ -n $selected ]] && continue
        for p in "${alternatives[@]}"; do if available "$p"; then selected=$p; break; fi; done
        if [[ -n $selected ]]; then MISSING+=("$selected"); else UNAVAILABLE+=("$group"); fi
    done
}
apt_ensure() {
    local -a groups=("$@")
    resolve_packages "${groups[@]}"
    if (( ${#MISSING[@]} == 0 && ${#UNAVAILABLE[@]} == 0 )); then printf 'Reusing installed APT packages.\n'; return; fi
    [[ $NO_INSTALL == false ]] || die "Missing host packages: ${MISSING[*]} ${UNAVAILABLE[*]} (--no-install)."
    command -v sudo >/dev/null || die 'Install sudo as root and grant your normal user administrative access.'
    sudo -v
    if [[ $APT_REFRESHED == false ]]; then sudo apt-get update; APT_REFRESHED=true; fi
    resolve_packages "${groups[@]}"
    if (( ${#UNAVAILABLE[@]} )) && [[ $ENABLE_UNIVERSE == true && $DISTRO_ID == ubuntu ]]; then
        sudo apt-get install -y software-properties-common
        sudo add-apt-repository -y universe
        sudo apt-get update
        resolve_packages "${groups[@]}"
    fi
    (( ${#UNAVAILABLE[@]} == 0 )) || die "No APT candidate for: ${UNAVAILABLE[*]}. Check enabled repositories and distribution compatibility (Ubuntu may need --enable-universe)."
    if (( ${#MISSING[@]} )); then
        printf 'Installing missing APT packages: %s\n' "${MISSING[*]}"
        sudo apt-get install -y "${MISSING[@]}"
    fi
    resolve_packages "${groups[@]}"
    (( ${#MISSING[@]} == 0 && ${#UNAVAILABLE[@]} == 0 )) || die 'Host package installation incomplete.'
}
assert_checkout() {
    local root=$1 url=$2 branch=${3:-} actual
    actual=$(git -C "$root" rev-parse --show-toplevel) || die "Not a Git checkout: $root"
    [[ $(canonical "$actual") == "$root" ]] || die "Not the checkout root: $root"
    actual=$(git -C "$root" remote get-url origin)
    [[ ${actual%.git} == "${url%.git}" ]] || die "Unexpected origin in $root: $actual (expected $url)."
    if [[ -n $branch ]]; then [[ $(git -C "$root" symbolic-ref --short HEAD) == "$branch" ]] || die "Expected branch $branch in $root"; fi
}
# Read the supported literal upstream format without sourcing or evaluating it.
read_requirements() {
    python3 - "$1" <<'PY'
import hashlib, pathlib, re, sys
root = pathlib.Path(sys.argv[1]); m = root/'mxe'
def read(p): return p.read_text(encoding='utf-8-sig')
def one(pattern, text, label):
    values = re.findall(pattern, text, re.M)
    if len(values) != 1: raise SystemExit(f'Unsupported or ambiguous upstream {label}: {values!r}')
    return values[0]
def digest(p): return hashlib.sha256(p.read_bytes()).hexdigest()
setup = read(m/'mxe-setup.sh'); pin = read(m/'mxe-last-known-good').replace('\\\n','')
rev = one(r'^\s*MXE_LAST_KNOWN_GOOD_REVISION\s*=\s*["\']?([a-fA-F0-9]{40})["\']?\s*$', pin, 'MXE revision')
active = '\n'.join(line for line in setup.splitlines() if not line.lstrip().startswith('#'))
patches = re.findall(r'^\s*apply_patch\s+([\w.-]+)\s*$', active, re.M)
# The helper definitions contain two forwarding calls; reject unsupported calls in prepare_sources.
prepare = one(r'(?ms)^prepare_sources\(\)\s*\{(.*?)^\}', active, 'prepare_sources function')
if re.search(r'^\s*(?:apply_patch_current|apply_patch_from_location|backout_patch)\s+', prepare, re.M): raise SystemExit('Unsupported upstream patch operation')
if len(re.findall(r'^\s*apply_patch\b', prepare, re.M)) != len(patches) or len(set(patches)) != len(patches): raise SystemExit('Unsupported upstream patch declaration')
plugin = one(r'MXE_PLUGIN_DIRS="\$\{MXE_ROOT_DIR\}/plugins/([\w.-]+)"', active, 'GCC plugin')
target = one(r'echo\s+"MXE_TARGETS\s*:=\s*([\w.-]+)"', active, 'MXE target')
packages = one(r'(?ms)^PACKAGES="([^"]+)"', active, 'MXE packages').replace('\\',' ').split()
if not packages or len(set(packages)) != len(packages) or any(not re.fullmatch(r'[A-Za-z0-9_.+-]+', p) for p in packages): raise SystemExit('Unsupported upstream package list')
aom = one(r'\bAOM_TAG="(v[\w.-]+)"', active, 'libaom tag')
nv = one(r'\bgit checkout ["\']?([\w./-]+)["\']?\s*\\', active, 'NVENC ref')
print(rev, target, plugin, aom, nv, digest(m/'install-libaom.bash'), sep='\n')
print(' '.join(packages)); print(' '.join(patches))
for p in patches:
    if not re.fullmatch(r'[A-Za-z0-9_.-]+',p) or p in ('.','..'): raise SystemExit('Invalid patch name')
    print(digest(m/(p+'.patch')))
PY
}
# Filter only the top-level Qt package requests; MXE resolves transitive dependencies.
# Unprefixed Qt5 recipes use legacy names. Reject an unknown Qt naming scheme
# rather than silently building an unselected Qt family.
select_mxe_packages() {
    local selected=$1 package family
    shift
    SELECTED_PACKAGES=()
    local has5=false has6=false
    for package in "$@"; do
        case $package in
            qttools|qtwinextras|qt5|qt5-*) family=5; has5=true;;
            qt6|qt6-*) family=6; has6=true;;
            qt*) die "Unclassified upstream Qt package: $package. Review target selection before building MXE.";;
            *) family=common;;
        esac
        case $selected:$family in
            Qt5:6|Qt6:5) ;;
            *) SELECTED_PACKAGES+=("$package");;
        esac
    done
    if [[ $selected != Qt6 && $has5 == false ]]; then die 'Upstream package list does not declare Qt5.'; fi
    if [[ $selected != Qt5 && $has6 == false ]]; then die 'Upstream package list does not declare Qt6.'; fi
}
# The legacy three-line state was only written after building the full package
# list. Preserve its identity and recognize both targets without rebuilding.
# New states append an explicit, canonical coverage line.
read_mxe_coverage() {
    local state=$1 expected=$2
    COVERAGE5=false COVERAGE6=false
    [[ ! -e $state ]] && return 0
    [[ -f $state ]] || die 'Invalid MXE state file.'
    if cmp -s "$state" "$expected"; then
        COVERAGE5=true COVERAGE6=true
        return 0
    fi
    local coverage
    for coverage in Qt5 Qt6 'Qt5 Qt6'; do
        if cmp -s "$state" <(cat "$expected"; printf 'targets=%s\n' "$coverage"); then
            case $coverage in
                Qt5) COVERAGE5=true;;
                Qt6) COVERAGE6=true;;
                'Qt5 Qt6') COVERAGE5=true COVERAGE6=true;;
            esac
            return 0
        fi
    done
    die 'MXE state differs from current host or requirements. Use a new automatic cache; existing toolchain retained.'
}
qt_mxe_present() {
    local qt=$1
    [[ -f $PREFIX/qt$qt/lib/cmake/Qt$qt/Qt${qt}Config.cmake && -s $PREFIX/qt$qt/bin/Qt${qt}Core.dll ]]
}
require_mxe_coverage() {
    local selected=$1
    if [[ $selected != Qt6 && $COVERAGE5 != true ]]; then die 'Qt5 provisioning is not recorded (--no-install). Run normally with --target Qt5 or Both.'; fi
    if [[ $selected != Qt5 && $COVERAGE6 != true ]]; then die 'Qt6 provisioning is not recorded (--no-install). Run normally with --target Qt6 or Both.'; fi
}
write_mxe_coverage() {
    local selected=$1 expected=$2 state=$3 temporary_state coverage=''
    # Keep completed other-family packages when switching targets.
    if [[ $selected != Qt6 ]]; then COVERAGE5=true; fi
    if [[ $selected != Qt5 ]]; then COVERAGE6=true; fi
    if [[ $COVERAGE5 == true ]] && qt_mxe_present 5; then coverage=Qt5; fi
    if [[ $COVERAGE6 == true ]] && qt_mxe_present 6; then coverage="${coverage:+$coverage }Qt6"; fi
    [[ -n $coverage ]] || die 'No completed Qt toolchain to record.'
    temporary_state=$(mktemp "$MXE/.state-XXXXXX")
    { cat "$expected"; printf 'targets=%s\n' "$coverage"; } > "$temporary_state"
    mv -T -- "$temporary_state" "$state"
}
verify_mxe() {
    local index=$RUN_DIR/expected-index p expected actual
    assert_checkout "$MXE" "$MXE_ORIGIN"
    [[ $(git -C "$MXE" rev-parse HEAD) == "$MXE_REV" ]] || die 'Existing MXE revision differs. Use a separate compatible toolchain; do not reset it.'
    rm -f -- "$index"
    GIT_INDEX_FILE="$index" git -C "$MXE" read-tree HEAD
    for p in "${PATCHES[@]}"; do GIT_INDEX_FILE="$index" git -C "$MXE" apply --cached "$SRC/mxe/$p.patch"; done
    expected=$(GIT_INDEX_FILE="$index" git -C "$MXE" diff --cached --no-ext-diff --no-color --binary HEAD | sha256sum)
    actual=$(git -C "$MXE" diff --no-ext-diff --no-color --binary HEAD | sha256sum)
    [[ $expected == "$actual" ]] || die 'MXE tracked changes do not match the upstream patch set. Existing toolchain preserved.'
    [[ -d $MXE/plugins/$GCC_PLUGIN ]] || die "Missing required MXE plugin: $GCC_PLUGIN"
}
qt_probe() {
    local major=$1 tool=$2 dir=$RUN_DIR/probe-$1
    [[ -x $tool ]] || return 1
    "$tool" -version 2>&1 | grep -Eq "(^|[^0-9])${major}\\.[0-9]+" || return 1
    mkdir -p "$dir"
    printf '%s\n' '<?xml version="1.0"?><TS version="2.1" language="es"><context><name>Test</name><message><source>Hello</source><translation>Hola</translation></message></context></TS>' > "$dir/test.ts"
    rm -f "$dir/test.qm"
    "$tool" "$dir/test.ts" -qm "$dir/test.qm" && [[ -s $dir/test.qm ]]
}
verify_archive() {
    python3 - "$1" "$2" <<'PY'
import pathlib, struct, sys, zipfile
archive, qt = sys.argv[1:]; root='avidemux_64/'
with zipfile.ZipFile(archive) as z:
    bad=z.testzip()
    if bad: raise SystemExit('Corrupt ZIP entry: '+bad)
    names=set(z.namelist()); required=['avidemux.exe','SDL3.dll','platforms/qwindows.dll']
    required += [f'Qt{qt}{x}.dll' for x in ('Core','Gui','Network','Widgets')]
    required += ['Qt5WinExtras.dll'] if qt=='5' else ['Qt6OpenGL.dll','Qt6OpenGLWidgets.dll']
    missing=[n for n in required if root+n not in names or not z.getinfo(root+n).file_size]
    if missing: raise SystemExit('Missing or empty runtime files: '+', '.join(missing))
    for name in ['avidemux.exe', *[x for x in required if x.endswith('.dll')]]:
        with z.open(root+name) as f:
            h=f.read(64)
            if len(h)<64 or h[:2]!=b'MZ': raise SystemExit('Invalid PE: '+name)
            offset=struct.unpack_from('<I',h,60)[0]
            if offset<64 or offset>z.getinfo(root+name).file_size-6: raise SystemExit('Invalid PE offset: '+name)
            f.seek(offset)
            if f.read(6)!=b'PE\0\0\x64\x86': raise SystemExit('Not AMD64 PE: '+name)
    print('Verified ZIP integrity, essential runtime files and AMD64 PE headers.')
PY
}
main() {
    local repo_arg='' base_arg='' dist_arg='' mxe_arg='' target='' jobs='' assume=false update=false
    NO_INSTALL=false ENABLE_UNIVERSE=false APT_REFRESHED=false
    while (( $# )); do
        case $1 in
            --repo-dir|--base-dir|--dist-dir|--mxe-root|--target|--jobs)
                (( $# >= 2 )) && [[ -n $2 && $2 != --* ]] || die "Missing value for $1"
                case $1 in --repo-dir) repo_arg=$2;; --base-dir) base_arg=$2;; --dist-dir) dist_arg=$2;; --mxe-root) mxe_arg=$2;; --target) target=$2;; --jobs) jobs=$2;; esac; shift;;
            --update-source) update=true;; --no-install) NO_INSTALL=true;; --enable-universe) ENABLE_UNIVERSE=true;;
            --assume-yes) assume=true;; --no-pause) NO_PAUSE=true;; --help|-h) usage; return;; *) die "Unknown option: $1";;
        esac; shift
    done
    [[ $assume == false || -n $target ]] || die '--assume-yes requires --target.'
    [[ $NO_INSTALL == false || $ENABLE_UNIVERSE == false ]] || die '--no-install conflicts with --enable-universe.'
    [[ -z $target || $target == Qt5 || $target == Qt6 || $target == Both ]] || die 'Target must be Qt5, Qt6 or Both.'
    [[ $EUID -ne 0 ]] || die 'Run as a normal user, not root or sudo.'
    [[ $(uname -m) == x86_64 ]] || die 'An x86-64 Linux host is required.'
    [[ -r /etc/os-release ]] || die 'Cannot identify Linux host.'
    # Standard OS metadata, not upstream shell code.
    . /etc/os-release
    DISTRO_ID=${ID:-unknown}; DISTRO_VERSION=${VERSION_ID:-unknown}
    for p in apt-get apt-cache dpkg-query flock realpath sha256sum nproc; do command -v "$p" >/dev/null || die "Missing host capability: $p"; done
    [[ $(dpkg --print-architecture) == amd64 ]] || die 'APT amd64 userspace required.'
    jobs=${jobs:-$(nproc)}
    [[ $jobs =~ ^[1-9][0-9]*$ ]] || die '--jobs must be a positive integer.'
    [[ $ENABLE_UNIVERSE == false || $DISTRO_ID == ubuntu ]] || die '--enable-universe applies only to Ubuntu.'
    trap cleanup EXIT
    trap 'on_error "$?" "$LINENO" "$BASH_COMMAND"' ERR
    trap 'exit 130' INT; trap 'exit 143' TERM
    local script_dir standalone=false choice parent p
    script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
    if [[ -n $repo_arg ]]; then SRC=$(canonical "$repo_arg"); source_layout "$SRC" || die 'The explicit --repo-dir is incomplete or missing.'; elif source_layout "$script_dir"; then SRC=$script_dir; else
        [[ ! -d $script_dir/avidemux_core ]] || die 'Incomplete Avidemux source beside script; specify --repo-dir.'
        SRC=$script_dir/avidemux2; standalone=true
    fi
    [[ $standalone == true || $update == false ]] || die '--update-source is standalone-only.'
    parent=$(dirname "$SRC"); BASE=$(canonical "${base_arg:-$parent/avidemux-toolchain}"); DIST=$(canonical "${dist_arg:-$parent/avidemux-build}")
    for p in "$SRC" "$BASE" "$DIST"; do safe_path "$p"; done
    separate "$SRC" "$BASE"; separate "$SRC" "$DIST"; separate "$BASE" "$DIST"
    if [[ -n $mxe_arg ]]; then MXE=$(canonical "$mxe_arg"); [[ -d $MXE ]] || die 'The explicit --mxe-root does not exist.'; safe_path "$MXE"; separate "$MXE" "$SRC"; separate "$MXE" "$DIST"; if within "$BASE" "$MXE"; then die 'MXE cannot contain the base directory.'; fi; fi
    if [[ -z $target ]]; then
        [[ -t 0 ]] || die 'An interactive console or explicit --target is required.'
        printf '\nSelect build target:\n\n  [1] Windows x64 (Qt5)\n  [2] Windows x64 (Qt6)\n  [3] Both\n\n  [0] Exit\n\n'
        while true; do
            read_choice 'Select an option [0-3]: '
            case $choice in
                0) CANCELLED=true; return;;
                1) target=Qt5; break;;
                2) target=Qt6; break;;
                3) target=Both; break;;
                *) echo 'Enter 0, 1, 2 or 3.';;
            esac
        done
    fi
    step 'Avidemux - Build configuration'
    printf 'Source       : %s\nSource mode  : %s\nToolchain    : %s\nExisting MXE : %s\nOutput       : %s\nTarget       : %s (Windows x64)\nHost         : %s %s\nJobs         : %s\nUpdate       : %s\nInstall      : %s\n' "$SRC" "$([[ $standalone == true ]] && echo Standalone || echo 'Existing checkout')" "$BASE" "${mxe_arg:-Automatic}" "$DIST" "$target" "$DISTRO_ID" "$DISTRO_VERSION" "$jobs" "$update" "$([[ $NO_INSTALL == true ]] && echo false || echo true)"
    if [[ $assume == false ]]; then
        while true; do
            read_choice 'Continue? [Y/N]: '
            case $choice in
                y|Y) break;;
                n|N) CANCELLED=true; return;;
                *) echo 'Enter Y or N.';;
            esac
        done
    fi
    mkdir -p -- "$BASE/logs" "$DIST"
    LOG=$(mktemp "$BASE/logs/build-$(date +%Y%m%d-%H%M%S)-XXXXXX.log")
    exec > >(tee -a "$LOG") 2>&1
    RUN_DIR=$(mktemp -d "$BASE/.run-XXXXXX")
    # Global per-user lock protects upstream's fixed /tmp compiler log names.
    local lockdir=${XDG_CACHE_HOME:-$HOME/.cache}/avidemux-build-bootstrapper
    mkdir -p "$lockdir"; exec 8>"$lockdir/build.lock"; flock -n 8 || die 'Another bootstrapper run is active for this user.'
    exec 9>"$BASE/.bootstrapper.lock"; flock -n 9 || die 'Toolchain cache is locked.'
    local source_key; source_key=$(printf '%s' "$SRC" | sha256sum); source_key=${source_key%% *}
    exec 7>"$lockdir/source-$source_key.lock"; flock -n 7 || die 'Source is locked.'
    unset MAKEFLAGS MFLAGS CMAKE_BUILD_PARALLEL_LEVEL EXTRA_MXE_PACKAGES AOM_TAG AOM_HOME QTDIR QT_SELECT EXTRA_CMAKE_DEFS
    step 'Checking host dependencies'
    # Native package names are a compatibility mapping, not Windows toolchain version pins.
    local -a host=(git ca-certificates build-essential autoconf automake autopoint bison bzip2 ccache check clang cmake curl file flex g++-multilib gettext git-lfs gperf intltool libc6-dev-i386 libbsd-dev libclang-dev libffi-dev libgdk-pixbuf-2.0-dev 'libgl-dev|libgl1-mesa-dev' libltdl-dev libncurses-dev libpcre2-dev libssl-dev libtool-bin libusb-1.0-0-dev libxml-parser-perl llvm-dev lzip make nasm ninja-build openssl '7zip|p7zip-full' patch perl pkg-config python3 python3-crcmod python3-mako python3-packaging python3-pefile python3-pkg-resources python3-setuptools python3-venv python3-yaml python-is-python3 ruby sed sqlite3 unzip util-linux wget xz-utils yasm zip nsis)
    [[ $target == Qt6 ]] || host+=(qttools5-dev-tools)
    apt_ensure "${host[@]}"
    step 'Acquiring source'
    if [[ $standalone == true ]]; then
        if [[ ! -e $SRC ]]; then
            CLONE_STAGE=$(mktemp -d "$parent/.avidemux-clone-XXXXXX")
            git clone --branch master --recurse-submodules "$UPSTREAM" "$CLONE_STAGE"
            source_layout "$CLONE_STAGE" || die 'Unexpected upstream layout.'
            mv -T -- "$CLONE_STAGE" "$SRC"; CLONE_STAGE=''
        else
            assert_checkout "$SRC" "$UPSTREAM" master
            if [[ $update == true ]]; then
                [[ -z $(git -C "$SRC" status --porcelain --untracked-files=normal) ]] || die 'Source checkout is dirty; no changes discarded.'
                git -C "$SRC" fetch --tags origin master
                git -C "$SRC" merge-base --is-ancestor HEAD FETCH_HEAD || die 'Not a fast-forward.'
                git -C "$SRC" merge --ff-only FETCH_HEAD
                git -C "$SRC" submodule update --init --recursive
            fi
        fi
    fi
    source_layout "$SRC" || die 'Incomplete Avidemux checkout.'
    [[ $(canonical "$(git -C "$SRC" rev-parse --show-toplevel)") == "$SRC" ]] || die 'Source must be a Git checkout root.'
    if [[ $standalone == true ]]; then git -C "$SRC" submodule update --init --recursive; fi
    [[ $target == Qt5 || -f $SRC/bootStrapCrossMingwQt6_mxe.sh ]] || die 'Selected checkout has no supported Qt6 bootstrap script.'
    [[ -f $SRC/avidemux/qt4/i18n/Ts.cmake ]] || die 'Translations missing; initialize the submodule in the existing checkout.'
    local source_commit source_diff; source_commit=$(git -C "$SRC" rev-parse HEAD)
    source_diff=$(git -C "$SRC" diff --no-ext-diff --no-color --binary HEAD | sha256sum); source_diff=${source_diff%% *}
    # Reject an incompatible native CMake before starting a lengthy MXE build.
    python3 - "$SRC" <<'PY_CMAKE'
import pathlib, re, subprocess, sys
root = pathlib.Path(sys.argv[1])
version = re.search(r'cmake version (\d+(?:\.\d+)+)', subprocess.check_output(['cmake','--version'], text=True))
if not version: raise SystemExit('Cannot determine native CMake version')
def parts(v): return tuple(int(x) for x in v.split('.')) + (0,)*(3-len(v.split('.')))
for rel in ('avidemux_core','avidemux/qt4','avidemux/cli','avidemux_plugins'):
    text = (root/rel/'CMakeLists.txt').read_text(encoding='utf-8-sig')
    m = re.search(r'^\s*cmake_minimum_required\s*\(\s*VERSION\s+(\d+(?:\.\d+)+)', text, re.I|re.M)
    if not m: raise SystemExit('Unsupported CMake minimum in '+rel)
    if parts(version.group(1)) < parts(m.group(1)): raise SystemExit(f'CMake {m.group(1)} or newer required by {rel}; installed {version.group(1)}')
print('Native CMake version:', version.group(1))
PY_CMAKE
    if [[ $target != Qt6 ]]; then
        qt_probe 5 /usr/lib/qt5/bin/lrelease || die 'Native Qt5 lrelease is missing or incompatible; check qttools5-dev-tools.'
    fi
    step 'Reading upstream requirements'
    read_requirements "$SRC" > "$RUN_DIR/requirements"
    local -a req; mapfile -t req < "$RUN_DIR/requirements"
    (( ${#req[@]} >= 8 )) || die 'Incomplete requirement metadata.'
    MXE_REV=${req[0]}; [[ ${req[1]} == "$WINDOWS_TARGET" ]] || die 'Unsupported upstream MXE target.'
    GCC_PLUGIN=${req[2]}; AOM_VERSION=${req[3]}; NV_REF=${req[4]}; AOM_SCRIPT_HASH=${req[5]}
    read -r -a PACKAGES <<< "${req[6]}"; read -r -a PATCHES <<< "${req[7]}"
    local -a SELECTED_PACKAGES
    select_mxe_packages "$target" "${PACKAGES[@]}"
    printf 'Selected MXE packages: %s\n' "${SELECTED_PACKAGES[*]}"
    local host_identity identity libc
    libc=$(getconf GNU_LIBC_VERSION) || die 'A compatible GNU libc userspace is required.'
    [[ $libc == glibc* ]] || die 'A compatible GNU libc userspace is required.'
    host_identity=$(printf '%s\n' "$DISTRO_ID" "$DISTRO_VERSION" "$(uname -m)" "$libc")
    identity=$( { cat "$RUN_DIR/requirements"; printf '%s\n' "$host_identity"; } | sha256sum); identity=${identity%% *}
    if [[ -z $mxe_arg ]]; then MXE=$BASE/mxe-${identity:0:20}/mxe; fi
    PREFIX=$MXE/usr/$WINDOWS_TARGET
    local mxe_path_key; mxe_path_key=$(printf '%s' "$MXE" | sha256sum); mxe_path_key=${mxe_path_key%% *}
    printf 'MXE revision : %s\nGCC plugin   : %s\nlibaom       : %s\nNVENC headers: %s\nMXE root     : %s\n' "$MXE_REV" "$GCC_PLUGIN" "$AOM_VERSION" "$NV_REF" "$MXE"
    step 'Preparing MXE'
    if [[ ! -e $MXE ]]; then
        [[ $NO_INSTALL == false ]] || die 'MXE missing (--no-install).'
        [[ -z $mxe_arg ]] || die '--mxe-root must identify an existing checkout.'
        mkdir -p -- "$(dirname "$MXE")"
        MXE_STAGE=$(mktemp -d "$(dirname "$MXE")/.mxe-clone-XXXXXX")
        git clone --no-checkout "$MXE_ORIGIN" "$MXE_STAGE"
        git -C "$MXE_STAGE" checkout --detach "$MXE_REV"
        for p in "${PATCHES[@]}"; do git -C "$MXE_STAGE" apply "$SRC/mxe/$p.patch"; done
        mv -T -- "$MXE_STAGE" "$MXE"; MXE_STAGE=''
    fi
    [[ ! -L $MXE && -d $MXE ]] || die 'MXE must be an ordinary directory.'
    exec 6>"$MXE/.avidemux-bootstrapper.lock"; flock -n 6 || die 'MXE is in use.'
    verify_mxe
    local state=$MXE/.avidemux-bootstrapper-state state_expected=$RUN_DIR/state
    [[ ! -L $state ]] || die "Unexpected state symlink: $state"
    printf '# Generated by bootstrap_and_build_interactive.sh. Records completed MXE and codec provisioning.\n# Deleting this file retains compiled packages; the next normal build revalidates/rebuilds auxiliary codecs.\n%s\n' "$identity" > "$state_expected"
    local COVERAGE5 COVERAGE6
    read_mxe_coverage "$state" "$state_expected"
    local recorded=false
    if [[ -f $state ]]; then recorded=true; fi
    local codec_state=$MXE/.avidemux-bootstrapper-codecs.sha256
    [[ ! -L $codec_state ]] || die 'Unexpected codec state symlink.'
    if [[ $recorded == true ]]; then
        if [[ ! -s $codec_state ]] || ! (cd "$PREFIX"; sha256sum --status -c "$codec_state"); then recorded=false; fi
    fi
    if [[ $NO_INSTALL == true && $recorded == false ]]; then die 'MXE has no compatible completed provisioning state; run normally once.'; fi
    if [[ $NO_INSTALL == true ]]; then require_mxe_coverage "$target"; fi
    # Respect upstream scripts that invoke nproc directly without editing them.
    mkdir -p "$RUN_DIR/bin"; local real_nproc; real_nproc=$(command -v nproc)
    printf '#!/bin/bash\nif (( $# == 0 )); then printf "%%s\\n" %q; else exec %q "$@"; fi\n' "$jobs" "$real_nproc" > "$RUN_DIR/bin/nproc"
    chmod +x "$RUN_DIR/bin/nproc"; export PATH="$RUN_DIR/bin:$MXE/usr/bin:$PATH"
    if [[ $NO_INSTALL == false ]]; then
        step 'Building or reusing MXE packages'
        make -C "$MXE" "MXE_TARGETS=$WINDOWS_TARGET" "MXE_PLUGIN_DIRS=$MXE/plugins/$GCC_PLUGIN" "JOBS=$jobs" MXE_SILENT_NO_NETWORK= "${SELECTED_PACKAGES[@]}"
    fi
    # Verify selected Qt outputs before provisioning codecs or recording coverage.
    if [[ $target != Qt6 ]]; then qt_mxe_present 5 || die 'Missing MXE Qt5.'; fi
    if [[ $target != Qt5 ]]; then qt_mxe_present 6 || die 'Missing MXE Qt6.'; fi
    [[ -x $MXE/usr/bin/$WINDOWS_TARGET-g++ ]] || die 'Cross compiler missing.'
    [[ $($MXE/usr/bin/$WINDOWS_TARGET-g++ -dumpmachine) == x86_64-w64-mingw32* ]] || die 'Unexpected cross compiler target.'
    "$MXE/usr/bin/$WINDOWS_TARGET-g++" --version
    local aom_pc=$PREFIX/lib/pkgconfig/aom.pc nv_pc=$PREFIX/lib/pkgconfig/ffnvcodec.pc
    if [[ $recorded == true ]] && ! (cd "$PREFIX"; sha256sum --status -c "$codec_state"); then recorded=false; fi
    if [[ $recorded == false || ! -s $aom_pc || ! -s $nv_pc || ! -s $PREFIX/include/ffnvcodec/nvEncodeAPI.h ]]; then
        [[ $NO_INSTALL == false ]] || die 'Auxiliary codec dependencies missing (--no-install).'
        step 'Preparing upstream libaom and NVENC headers'
        # Never delete the previous scripts' AOM/NVENC source trees.
        local aux=$BASE/aux-${identity:0:20}; mkdir -p "$aux/aom-work"
        AOM_TAG="$AOM_VERSION" AOM_HOME="$aux/aom-work" bash "$SRC/mxe/install-libaom.bash" "$MXE"
        if [[ ! -d $aux/nv-codec-headers ]]; then git clone --branch "$NV_REF" https://github.com/FFmpeg/nv-codec-headers.git "$aux/nv-codec-headers"; fi
        assert_checkout "$aux/nv-codec-headers" https://github.com/FFmpeg/nv-codec-headers.git
        [[ $(git -C "$aux/nv-codec-headers" symbolic-ref --short HEAD) == "$NV_REF" || $(git -C "$aux/nv-codec-headers" describe --tags --exact-match 2>/dev/null || :) == "$NV_REF" ]] || die 'Unexpected NVENC source ref.'
        make -C "$aux/nv-codec-headers" "PREFIX=$PREFIX" install
    fi
    [[ -s $aom_pc && -s $nv_pc && -s $PREFIX/include/ffnvcodec/nvEncodeAPI.h ]] || die 'Auxiliary codec installation incomplete.'
    [[ $(sed -n 's/^Version:[[:space:]]*//p' "$aom_pc") == "${AOM_VERSION#v}" ]] || die 'libaom version differs from upstream pin.'
    if [[ $NO_INSTALL == false ]]; then
        (cd "$PREFIX"; sha256sum lib/pkgconfig/aom.pc lib/pkgconfig/ffnvcodec.pc include/ffnvcodec/nvEncodeAPI.h) > "$RUN_DIR/codec-hashes"
        local temporary_state
        temporary_state=$(mktemp "$MXE/.state-XXXXXX"); cp -- "$RUN_DIR/codec-hashes" "$temporary_state"; mv -T -- "$temporary_state" "$codec_state"
        write_mxe_coverage "$target" "$state_expected" "$state"
    fi
    local -a qts; case $target in Qt5) qts=(5);; Qt6) qts=(6);; Both) qts=(5 6);; esac
    local qt tool build_dir bootstrap archive stamp candidate; local -a archives args
    OUTPUT_STAGE=$(mktemp -d "$DIST/.staging-XXXXXX")
    for qt in "${qts[@]}"; do
        step "Checking Qt$qt toolchain"
        [[ -f $PREFIX/qt$qt/lib/cmake/Qt$qt/Qt${qt}Config.cmake && -s $PREFIX/qt$qt/bin/Qt${qt}Core.dll ]] || die "Missing MXE Qt$qt."
        bootstrap=$SRC/bootStrapCrossMingwQt${qt}_mxe.sh
        [[ -f $bootstrap ]] || die "Missing upstream Qt$qt bootstrap script."
        build_dir=$BASE/objects/$source_key/${identity:0:20}/${mxe_path_key:0:20}/qt$qt
        mkdir -p "$build_dir"
        tool=''
        if [[ $qt == 5 ]]; then
            candidate=/usr/lib/qt5/bin/lrelease
            if qt_probe 5 "$candidate"; then tool=$candidate; fi
        else
            for candidate in "$MXE/usr/x86_64-pc-linux-gnu/qt6/bin/lrelease" "$MXE/usr/x86_64-pc-linux-gnu/qt6/libexec/lrelease" /usr/lib/qt6/bin/lrelease /usr/lib/qt6/libexec/lrelease; do
                if qt_probe 6 "$candidate"; then tool=$candidate; break; fi
            done
        fi
        [[ -n $tool ]] || die "Native Qt$qt lrelease is missing or incompatible."
        # Ts.cmake expects QTDIR/bin/lrelease. Keep the adapter path stable across builds.
        mkdir -p "$build_dir/.host-qt/bin"
        ln -sfn -- "$tool" "$build_dir/.host-qt/bin/lrelease"
        export QTDIR=$build_dir/.host-qt; export QT_SELECT=$qt
        # Upstream recreates this generated installation prefix on each build.
        [[ ! -L $PREFIX/out && ! -L $PREFIX/out/avidemux ]] || die 'Unexpected symbolic link in generated install path.'
        step "Build Avidemux Qt$qt"
        touch "$RUN_DIR/build-start"
        args=(--rebuild "--mxe-root=$MXE"); [[ $qt != 5 ]] || args=(--64 "${args[@]}")
        (cd "$build_dir"; bash "$bootstrap" "${args[@]}")
        [[ -s $PREFIX/out/avidemux/avidemux.exe ]] || die 'Installed executable missing.'
        mapfile -d '' -t archives < <(find "$build_dir" -maxdepth 2 -type f -name "avidemux_r*_win64Qt${qt}.zip" -newer "$RUN_DIR/build-start" -print0)
        (( ${#archives[@]} == 1 )) || die "Expected exactly one fresh Qt$qt ZIP, got ${#archives[@]}."
        archive=${archives[0]}; verify_archive "$archive" "$qt"
        cp -- "$archive" "$OUTPUT_STAGE/"
        for p in /tmp/logbuildMingw*; do if [[ -f $p && ! -L $p && -O $p && $p -nt $RUN_DIR/build-start ]]; then cp -- "$p" "$LOG.Qt$qt.${p##*/}"; fi; done
    done
    step 'Exporting distribution'
    [[ $(git -C "$SRC" rev-parse HEAD) == "$source_commit" ]] || die 'Source revision changed during compilation.'
    local final_diff; final_diff=$(git -C "$SRC" diff --no-ext-diff --no-color --binary HEAD | sha256sum); final_diff=${final_diff%% *}
    [[ $source_diff == "$final_diff" ]] || die 'Tracked source changes differ after compilation.'
    read_requirements "$SRC" > "$RUN_DIR/requirements-final"; cmp -s "$RUN_DIR/requirements" "$RUN_DIR/requirements-final" || die 'Upstream toolchain requirements changed during compilation.'
    (cd "$OUTPUT_STAGE"; sha256sum -- *.zip > SHA256SUMS.txt; printf 'Avidemux commit: %s\nTracked source diff SHA-256: %s\nTarget: %s\nMXE revision: %s\nGCC plugin: %s\nlibaom: %s\nNVENC ref: %s\nHost: %s %s\nJobs: %s\nMXE root: %s\nLog: %s\n' "$source_commit" "$source_diff" "$target" "$MXE_REV" "$GCC_PLUGIN" "$AOM_VERSION" "$NV_REF" "$DISTRO_ID" "$DISTRO_VERSION" "$jobs" "$MXE" "$LOG" > build-info.txt; cat SHA256SUMS.txt >> build-info.txt)
    if [[ ${AVIDEMUX_GUEST_RUN:-0} == 1 ]]; then
        # The private guest marker carries target identity for verified re-export.
        stamp=$DIST/$(date +%Y-%m-%d_%H-%M-%S-%N)-$target
    else
        stamp=$(publication_path "$DIST")
    fi
    [[ ! -e $stamp ]] || die 'Output directory already exists.'
    mv -T -- "$OUTPUT_STAGE" "$stamp"; OUTPUT_STAGE=''
    step 'Build completed'; printf 'Output: %s\nLog: %s\n' "$stamp" "$LOG"
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then main "$@"; fi

#!/usr/bin/env bash
# Copyright 2026 ElektroStudios. SPDX-License-Identifier: MIT
# This file contains the Bash commands that the Windows bootstrapper runs
# inside its dedicated Debian guest, under either WSL2 or VMware Workstation.
# PowerShell carries a copy of this file and sends the commands to Debian.
# Windows users do not need this file on disk. Direct Linux builds already
# run on a Linux host and never need this guest setup or control layer.
#
# PowerShell selects one operation each time it calls the embedded copy.
#   setup   Prepare the guest as root and establish its ownership marker.
#   upload  Verify and store the Linux build script in the guest.
#   run     Launch that script as the unprivileged builder user, then
#           record the completed output so Windows can export it.
#   cancel  Stop only the process group belonging to the requested build.
#
# Do not run this file as a standalone installer. To change guest behavior,
# edit this source, then run python3 tools/sync_embedded_payload.py from
# the repository root. Until then, Windows will still run the old copy.
set -Eeuo pipefail
export LC_ALL=C
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
unset BASH_ENV ENV CDPATH OMP_NUM_THREADS OMP_THREAD_LIMIT
umask 022
readonly ROOT=/home/builder/avidemux-workspace
readonly MARKER=/etc/avidemux-wsl-bootstrapper.owner
fail() { printf 'ERROR [Linux guest]: %s\n' "$*" >&2; exit 1; }
valid_token() { [[ $1 =~ ^[0-9a-f]{32}$ ]] || fail 'Invalid ownership or run token.'; }
check_host() {
    [[ $(uname -m) == x86_64 && $(dpkg --print-architecture) == amd64 ]] || fail 'amd64 Linux required.'
    if [[ $(uname -r) != *microsoft* && $(uname -r) != *Microsoft* ]]; then
        [[ $(systemd-detect-virt --vm 2>/dev/null || :) == vmware ]] || fail 'Expected WSL2 or VMware guest.'
    fi
    . /etc/os-release
    [[ ${ID:-} == debian && ${VERSION_ID:-} == 13 && ${VERSION_CODENAME:-} == trixie ]] || fail 'Expected Debian 13 (Trixie).'
}
check_owner() {
    valid_token "$1"
    [[ -f $MARKER && ! -L $MARKER && $(stat -c '%u' "$MARKER") == 0 && $(cat "$MARKER") == "$1" ]] || fail 'Distribution ownership does not match; refusing to modify it.'
}
check_ext4() {
    local actual
    actual=$(realpath -e -- "$1") || fail "Missing path: $1"
    [[ $actual == "$1" && $actual =~ ^/[a-zA-Z0-9_./+@-]+$ && $actual != / ]] || fail "Unsafe or noncanonical path: $1"
    [[ $(stat -f -c %T -- "$actual") == ext2/ext3 ]] || fail "Linux ext4 filesystem required: $actual"
    [[ $(findmnt -n -o FSTYPE --target "$actual") == ext4 ]] || fail "Not ext4: $actual"
}
setup() {
    local token=$1 initial=$2 noinstall=$3
    [[ $EUID == 0 ]] || fail 'Guest setup requires root.'
    check_host; valid_token "$token"
    if [[ ! -e $MARKER ]]; then
        [[ $initial == true && $noinstall == false && ! -L $MARKER ]] || fail 'Unrecognized distribution.'
        (set -o noclobber; printf '%s\n' "$token" > "$MARKER")
        chmod 0444 "$MARKER"
    fi
    check_owner "$token"
    if [[ $noinstall == false ]]; then
        export DEBIAN_FRONTEND=noninteractive
        if ! command -v sudo >/dev/null || ! command -v flock >/dev/null || ! command -v findmnt >/dev/null || ! command -v ps >/dev/null; then
            apt-get update
            apt-get install -y --no-install-recommends sudo util-linux ca-certificates procps
        fi
        if ! id builder >/dev/null 2>&1; then useradd --create-home --shell /bin/bash builder; fi
        [[ $(id -u builder) != 0 && $(getent passwd builder | cut -d: -f6) == /home/builder ]] || fail 'Unexpected builder account.'
        # Dedicated, user-owned guest only. Do not grant privileges on Windows or other distros.
        local sudoers=/etc/sudoers.d/avidemux-builder tmp
        tmp=$(mktemp /etc/sudoers.d/.avidemux-XXXXXX)
        printf '%s\n' 'Defaults:builder env_keep += "DEBIAN_FRONTEND"' 'builder ALL=(root) NOPASSWD: /usr/bin/apt-get' > "$tmp"
        chmod 0440 "$tmp"; visudo -cf "$tmp" >/dev/null
        [[ ! -L $sudoers ]] || fail 'Unexpected sudo policy symlink.'
        if [[ -e $sudoers ]]; then cmp -s "$tmp" "$sudoers" || { rm -f "$tmp"; fail 'Unexpected existing builder sudo policy.'; }; rm -f "$tmp"; else mv -T -- "$tmp" "$sudoers"; fi
        [[ ! -L /home/builder && ! -L $ROOT ]] || fail 'Unexpected workspace link.'
        install -d -o builder -g "$(id -gn builder)" -m 0755 "$ROOT"
        # Docker base images normally have no wsl.conf. Preserve user modifications.
        if [[ $(uname -r) == *[Mm]icrosoft* && ! -e /etc/wsl.conf ]]; then
            printf '%s\n' '[user]' 'default=builder' '' '[interop]' 'appendWindowsPath=false' > /etc/wsl.conf
        fi
    fi
    command -v sudo >/dev/null && command -v flock >/dev/null && command -v findmnt >/dev/null && command -v ps >/dev/null || fail 'Missing guest prerequisites (--no-install).'
    [[ $(id -u builder) != 0 && $(getent passwd builder | cut -d: -f6) == /home/builder ]] || fail 'Missing or invalid builder account.'
    check_ext4 "$ROOT"
    [[ $(stat -c %u "$ROOT") == "$(id -u builder)" ]] || fail 'Workspace has unexpected owner.'
    printf 'Debian 13 build environment ready.\n'
}
# Run mode is invoked as builder. Payload comes over stdin via a separate upload.
# Retain a unique run directory, output and logs. A single guest lock protects all runs.
run_build() {
    local token=$1 run=$2 target=$3 jobs=$4 update=$5 noinstall=$6 repo=$7 mxe=$8 engine=$9
    valid_token "$run"; check_owner "$token"; check_host
    [[ $EUID != 0 && $(id -un) == builder ]] || fail 'Build must run as builder.'
    [[ $target == Qt5 || $target == Qt6 || $target == Both ]] || fail 'Invalid target.'
    [[ $jobs =~ ^[1-9][0-9]*$ ]] || fail 'Invalid job count.'
    check_ext4 "$ROOT"
    [[ $repo == '-' ]] || check_ext4 "$repo"
    [[ $mxe == '-' ]] || check_ext4 "$mxe"
    [[ $engine =~ ^/home/builder/avidemux-workspace/engines/[0-9a-f]{64}/bootstrap_and_build_interactive\.sh$ && -f $engine && ! -L $engine ]] || fail 'Invalid engine path.'
    [[ $(sha256sum "$engine" | cut -d' ' -f1) == "$(basename "$(dirname "$engine")")" ]] || fail 'Engine checksum mismatch.'
    mkdir -p "$ROOT/runs"; exec 5>"$ROOT/.coordinator.lock"; flock -n 5 || fail 'Another Windows-coordinated build is active.'
    local work=$ROOT/runs/$run
    mkdir -- "$work"; mkdir -- "$work/dist"
    printf '%s\n' "$(basename "$(dirname "$engine")")" > "$work/engine.sha256"
    # Engine default source lives beside the engine. A stable launch path avoids source/cache relocation on upgrades.
    local stable=$ROOT/bootstrap_and_build_interactive.sh temp
    temp=$(mktemp "$ROOT/.engine-XXXXXX"); cp -- "$engine" "$temp"; chmod 0755 "$temp"; mv -T -- "$temp" "$stable"
    local -a args=(--target "$target" --jobs "$jobs" --base-dir "$ROOT/avidemux-toolchain" --dist-dir "$work/dist" --assume-yes --no-pause)
    [[ $update == false ]] || args+=(--update-source)
    [[ $noinstall == false ]] || args+=(--no-install)
    [[ $repo == '-' ]] || args+=(--repo-dir "$repo")
    [[ $mxe == '-' ]] || args+=(--mxe-root "$mxe")
    export HOME=/home/builder USER=builder LOGNAME=builder DEBIAN_FRONTEND=noninteractive AVIDEMUX_GUEST_RUN=1
    # setsid gives this run its own process group. Only the exact recorded live group is cancelled.
    setsid --wait bash -c 'printf "%s\n" "$$" > "$1"; shift; exec bash "$@"' bash "$work/pid" "$stable" "${args[@]}" &
    local child=$!
    trap 'cancel_run "$token" "$run" || :; exit 130' INT
    trap 'cancel_run "$token" "$run" || :; exit 143' TERM HUP
    local rc=0; wait "$child" || rc=$?
    trap - INT TERM HUP
    rm -f -- "$work/pid"
    (( rc == 0 )) || exit "$rc"
    publish_result "$work" "$target"
}
publish_result() {
    local work=$1 target=$2 name
    local -a dirs; mapfile -d '' -t dirs < <(find "$work/dist" -mindepth 1 -maxdepth 1 -type d ! -name '.*' -print0)
    (( ${#dirs[@]} == 1 )) || fail 'Expected one published result for this run.'
    name=${dirs[0]##*/}
    [[ $name =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}_[0-9]{2}-[0-9]{2}-[0-9]{2}-[0-9]+-(Qt5|Qt6|Both)$ && $name == *-"$target" ]] || fail 'Unexpected distribution name.'
    [[ -s ${dirs[0]}/SHA256SUMS.txt && -s ${dirs[0]}/build-info.txt ]] || fail 'Missing result metadata.'
    printf '%s\n' "$name" > "$work/result.tmp"
    mv -T -- "$work/result.tmp" "$work/result.txt"
}
cancel_run() {
    local token=$1 run=$2 work pid pgid
    check_owner "$token"; valid_token "$run"; work=$ROOT/runs/$run
    [[ -f $work/pid && ! -L $work/pid ]] || return 0
    read -r pid < "$work/pid"; [[ $pid =~ ^[1-9][0-9]*$ ]] || fail 'Invalid PID record.'
    [[ -r /proc/$pid/cmdline && $(stat -c %u /proc/"$pid") == "$EUID" ]] || return 0
    # Verify original stable engine and exact per-run output path in live argv before signaling.
    grep -zFxq -- "$ROOT/bootstrap_and_build_interactive.sh" /proc/"$pid"/cmdline || return 0
    grep -zFxq -- "$work/dist" /proc/"$pid"/cmdline || return 0
    pgid=$(ps -o pgid= -p "$pid" | tr -d ' '); [[ $pgid == "$pid" ]] || return 0
    kill -TERM -- "-$pid" || :
}
upload_engine() {
    local token=$1 digest=$2 dir tmp
    check_owner "$token"; check_ext4 "$ROOT"
    [[ $EUID != 0 && $(id -un) == builder && $digest =~ ^[0-9a-f]{64}$ ]] || fail 'Invalid engine upload.'
    dir=$ROOT/engines/$digest
    mkdir -p -- "$dir"; check_ext4 "$dir"
    tmp=$(mktemp "$dir/.upload-XXXXXX")
    trap 'rm -f -- "$tmp"' EXIT
    printf '%s' "$AVIDEMUX_ENGINE_B64" | base64 -d > "$tmp"
    [[ $(sha256sum "$tmp" | cut -d' ' -f1) == "$digest" ]] || fail 'Uploaded engine checksum mismatch.'
    if [[ -e $dir/bootstrap_and_build_interactive.sh ]]; then
        [[ ! -L $dir/bootstrap_and_build_interactive.sh ]] && cmp -s "$tmp" "$dir/bootstrap_and_build_interactive.sh" || fail 'Existing engine cache mismatch.'
    else
        chmod 0755 "$tmp"; mv -T -- "$tmp" "$dir/bootstrap_and_build_interactive.sh"
    fi
    rm -f -- "$tmp"; trap - EXIT
}
if [[ ${BASH_SOURCE[0]:-} == "$0" || -z ${BASH_SOURCE[0]:-} ]]; then
case ${1:-} in
    upload) shift; [[ $# == 2 ]] || fail 'Invalid upload arguments.'; upload_engine "$@";;
    setup) shift; [[ $# == 3 ]] || fail 'Invalid setup arguments.'; setup "$@";;
    run) shift; [[ $# == 9 ]] || fail 'Invalid build arguments.'; run_build "$@";;
    cancel) shift; [[ $# == 2 ]] || fail 'Invalid cancellation arguments.'; cancel_run "$@";;
    *) fail 'Invalid guest operation.';;
esac
fi

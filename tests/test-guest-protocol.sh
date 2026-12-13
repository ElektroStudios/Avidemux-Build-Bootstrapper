#!/usr/bin/env bash
# Offline protocol fixtures. No WSL, package installation, or MXE compilation.
set -Eeuo pipefail
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)/tools/wsl-guest.sh"
work=$(mktemp -d); trap 'rm -rf -- "$work"' EXIT
count=0
pass() { count=$((count+1)); printf 'PASS: %s\n' "$1"; }
reject() { if ("$@") >/dev/null 2>&1; then printf 'Unexpected success: %s\n' "$*" >&2; exit 1; fi; }
valid_token 0123456789abcdef0123456789abcdef; pass 'Valid run token'
reject valid_token '../../root'; pass 'Reject path injection'
mkdir -p "$work/dist/.staging-stale"
reject publish_result "$work" Qt5; pass 'Ignore unfinished staging directories'
name=2026-12-12_01-02-03-123456789-Qt5
mkdir -p "$work/dist/$name"
reject publish_result "$work" Qt5; pass 'Reject missing metadata'
printf 'fixture\n' > "$work/dist/$name/SHA256SUMS.txt"
printf 'fixture\n' > "$work/dist/$name/build-info.txt"
reject publish_result "$work" Qt6; pass 'Reject wrong target'
publish_result "$work" Qt5
[[ $(cat "$work/result.txt") == "$name" ]]; pass 'Publish exact fresh result marker'
mkdir "$work/dist/2026-12-12_01-02-03-987654321-Qt5"
reject publish_result "$work" Qt5; pass 'Reject ambiguous result directories'
printf '\n%d guest protocol fixture tests passed.\n' "$count"

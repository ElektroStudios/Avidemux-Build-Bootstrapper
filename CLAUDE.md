# Claude Instructions

Shared repository instructions:

@AGENTS.md

## Project skills

Use the mandatory project skill specified in `AGENTS.md`.
Prefer `.claude/skills/avidemux-build-bootstrapper/SKILL.md`.
If unavailable, fall back to `.agents/skills/avidemux-build-bootstrapper/SKILL.md`.
Never load both copies simultaneously. Resolve references relative to the selected skill directory. Read all mandatory and relevant task references before making changes.

Report inaccessible instructions explicitly; never invent their contents or claim compliance with unread material.

## Repository layout

Maintain the standalone entry point at `src/Windows/avidemux-build-bootstrapper.ps1`. Keep `tests/` at the root and run the PowerShell tests from there. Resolve standalone defaults beside the script, including when it lives in `src/Windows/`. Keep existing checkout behavior and explicit overrides.

Keep `src/Windows/avidemux-build-bootstrapper.ps1` and `src/Linux/avidemux-build-bootstrapper.sh` standalone. The Windows script embeds the Linux entry point and `tools/wsl-guest.sh`. After editing either Bash source, run `python3 tools/sync_embedded_payload.py` and verify with `--check`. Neither entry point reads the tools directory at runtime. Keep host and guest CPU counts together, followed by installed, available and allocated RAM in GiB.

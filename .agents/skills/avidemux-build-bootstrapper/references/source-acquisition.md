# Source acquisition

Standalone origin: https://github.com/mean00/avidemux2.git, branch master. Clone complete history/tags and recursively initialize submodules using upstream configuration. Reuse existing checkout by default; verify root, origin, branch. Explicit --update-source only in standalone mode; refuse dirty checkout and non-fast-forward history. Never reset, force pull, switch an existing branch, replace unrelated destinations or silently substitute a fork.

Existing checkout mode builds the selected revision and local edits without updating or changing branches. Require a Git root and initialized translation submodule; do not overwrite local submodule edits. No hardcoded personal home path, PR revision, branch or i18n URL workaround for official source. Upstream-required MXE patches are distinct from Avidemux changes.

Place application build directories outside source checkout. Record selected source commit and inspect requirement changes before exporting. A dirty source revision is not reproducible from commit alone; document that local modifications are included.

For the Windows coordinator, perform all Git operations as `builder` on ext4 within the managed distribution. Default stable source path `/home/builder/avidemux-workspace/avidemux2`; the versioned payload cache must never change this path. Windows `-RepoDir` identifies an existing Linux Git root, not a Windows or UNC path. Do not auto-clone/copy a Windows tree without explicit semantics. Keep the source/update contracts above; no source patches to accommodate WSL.

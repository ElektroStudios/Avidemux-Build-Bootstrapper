# Safety and integrity

Use normal-user builds; sudo only for host build dependency provisioning and explicitly requested package repository configuration. No guest integration software, unrelated system service changes or automatic repository changes. Never disable TLS verification or MXE recipe checksum checks. Trust existing local tools and source only within documented scope; do not claim verified signatures or complete cache integrity.

Use canonical short, non-nested source/cache/output paths. Reject unsupported path characters and unsafe installation-prefix symlinks. Cleanup only uniquely owned staging and runtime directories; do not delete completed packages, existing source or previous outputs. Protect source/cache/MXE with locks and serialize per-user runs because upstream uses fixed /tmp compiler logs. Do not read other users' logs or follow log symlinks. Document concurrent manual/cross-user builds as unsupported.

Check every significant command exit status. Preserve logs on failure. Keep the toolchain on cancellation and allow retries. Do not silently ignore provisioning failures or claim a missing executable is usable. State files are generated metadata, not trusted signatures; validate their identity and selected hashes, never execute them as code.

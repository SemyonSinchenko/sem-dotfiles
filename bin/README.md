# bin/

Scripts run by hand. Nothing here is called by `guix home` or the OS image.

## Install and roll back (on the host)

| script | what it does |
|---|---|
| `install-os.sh` | Moves Fedora Silverblue onto the derived image from `os/Containerfile`: `/gnu`, `guix-daemon`, and the SELinux policy for Guix. Phases run in order and are idempotent; `--dry-run` only prints the commands: `preflight` → `build` → `rebase` → reboot → `verify`. Later use: `upgrade` rebuilds the image on a fresh base, `rollback` goes back one deployment, `status` lists the phases already done. Run it in a VM first. |
| `legacy-dotfiles.sh` | Keeps the pre-Guix dotfiles usable while you migrate. `backup` copies them before the first `guix home reconfigure`. `retire` removes old files that shadow the generated ones (e.g. `~/.gitconfig`). `restore` puts the old files back after you boot an OS deployment without `/gnu`; it needs no Guix. **Temporary:** delete it once the old deployment is unpinned. A fresh machine has no legacy dotfiles. |

| `sem-kdbx-check` | Compares the KeePassXC database with `secrets/registry.sexp` and `secrets/value-hashes.tsv`. `list` prints the entries the database must have; `check [DB]` asks for the password and reports missing entries, hash mismatches, values with no hash line yet, and SSH/GPG entries without an attachment. Values are never printed. Python with pykeepass: `uv run --script bin/sem-kdbx-check …` (no Guix), or `guix shell python python-pykeepass`. The registry is parsed as data, never evaluated. |

The order of these steps is in the top-level `README.md` (restore and rollback sections).

## Check changes (before a commit or a rollout)

| script | what it does |
|---|---|
| `sysconfig-check.sh` | The Guix checks behind the pre-commit hooks. `sysconfig-check.sh STEP` runs one step: `build` (`guix home build`, ~7 s), `lint` (the `sem` channel, ~11 s), `container` (`guix home container` smoke test, ~10 s), `ert` (`tests/sem-secrets/`, ~4 s), `kdbx` (`tests/kdbx-check/` and the registry reader of `sem-kdbx-check`, ~10 s), `agentrun` (`tests/agent-run/`: `agents/sem-agent-run`, with a launch over a throwaway gnome-keyring Secret Service; time not measured), `gulie` (Guile linter on the given modules, configured in `.gulie.sexp`, ~1 s + 0.3 s per file), or `flags`. `flags` prints LOUD flags for changes to read by eye: the secrets registry, activation code, new URLs, `os/`, and the hooks. Times are for a warm store. With no arguments, it runs every hook of stage `manual` over the worktree; agents use this, since they cannot stage. `SEM_GUIX=volume\|host` picks the Guix daemon; `dev/bootstrap-guix.sh` starts one in a container. |
| `gulie-run` | Runs the [gulie](https://git.teralink.net/tribes/gulie) linter inside `guix repl`, one child process per file. Called by `sysconfig-check.sh gulie`; the package is `gulie` in `sem/packages/devtools.scm`. |
| `gitleaks-worktree.sh` | Runs gitleaks over the working tree without a commit: it copies the non-ignored files to a temp dir and scans them there. This is the `gitleaks-worktree` hook (stage `manual`) in `.pre-commit-config.yaml`. |

## Conventions

* `install-os.sh`, `sysconfig-check.sh`, `sem-kdbx-check` and `gitleaks-worktree.sh` find the repository root on their own, so you can run them from any directory. `legacy-dotfiles.sh` works only on `~`.
* Guix is always called through the pin: `guix time-machine -C channels.scm -- …`.
* `install-os.sh` needs `sudo`, `podman` and `rpm-ostree`. `legacy-dotfiles.sh` needs only bash and coreutils, so it works on a deployment without Guix.

The agent sandbox (`guix-sandbox.sh`, `bootstrap-guix.sh`) is in `dev/`.

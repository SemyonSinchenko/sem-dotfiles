# sysconfig

Declarative configuration of a workstation. Fedora Silverblue 45 is a thin
layer: kernel, GNOME, drivers. Everything else is Guix (`guix home`) and
this repository.

**This repo plus the KeePassXC database is enough to restore the system from
scratch and to roll it back.** Git holds only what that takes. Agent notes,
reports and memory live in `.agents/memory/`, outside git (`AGENTS.md`).

## What is in git

```
channels.scm   Guix pin; every Guix command runs via guix time-machine -C channels.scm --
home/          home.scm and its modules: shell, emacs, services, configs, flatpak, secrets,
               desktop, fonts, gnome (extensions), toolbox (+ toolboxes.sexp: Toolbx list)
sem/           the `sem` channel: packages/ (prebuilt binaries, toolchains, Emacs, apps),
               services/ (home services), build/, secrets/ (registry → files)
secrets/       registry.sexp (secret metadata, no values); value-hashes.tsv (length and
               sha256 prefix of each value); README.md (schema)
agents/        agent accounts and their static files (CLAUDE.md, AGENTS.md);
               sem-agent-run (starts an ACP agent with the secrets of one launch)
dconf/ dotfiles/ flatpak/ emacs/   app config (emacs/: later, via git subtree)
os/            derived Silverblue image: /gnu, guix-daemon, SELinux
bin/           install-os.sh, legacy-dotfiles.sh, sysconfig-check.sh … (bin/README.md)
Makefile       entry points for the steps below (`make help`)
tests/         ERT tests for sem-secrets.el
dev/           agent sandbox, a separate sub-project (dev/README.md)
.gitignore     an allowlist; .gitleaks.toml and .pre-commit-config.yaml check for secrets
```

## Restore from scratch

1. **OS image with Guix.** One reboot; to undo, `sudo rpm-ostree rollback`.
   ```sh
   make os-snapshot os-pin             # when switching an existing system
   make os-deploy                      # preflight, build (BUILD_NETWORK=host), rebase
   systemctl reboot
   make os-verify                      # guix build hello, gc --verify, AVC
   ```
   (`make` only calls `bin/install-os.sh preflight|build|rebase|verify`.)
2. **Secrets.** Values are in the KeePassXC database
   `~/Nextcloud/sem.kdbx` (not in git; Nextcloud keeps it), at the `:vault` paths of
   the registry (`secrets/README.md`). `bin/sem-kdbx-check list` prints the
   entries the database must have; `check` opens the database and reports
   missing entries and values that do not match `secrets/value-hashes.tsv`,
   without printing values (no Guix needed):
   ```sh
   uv run --script bin/sem-kdbx-check check     # asks for the database password
   ```
   One entry through the Secret Service (KeePassXC running and unlocked):
   ```sh
   v=$(secret-tool lookup Path /AI/deepseek); printf '%s\t%s\n' "${#v}" "$(printf %s "$v" | sha256sum | cut -c1-12)"; unset v
   ```
   Outside the repo you also need `~/.config/git/identity` (name, email,
   signingkey).
3. **User environment:**
   ```sh
   bin/legacy-dotfiles.sh backup         # before the first reconfigure, only when migrating an old system
   SEM_EMACS_CONFIG=… guix time-machine -C channels.scm -- home reconfigure -L . home/home.scm
   bin/legacy-dotfiles.sh retire         # an old ~/.gitconfig would shadow the generated one
   ```
   `SEM_EMACS_CONFIG` points to the Emacs config while it is not yet in
   `emacs/`. Without it, `~/.emacs.d` points to the empty `emacs/`.
4. **Hooks** (before the first commit):
   ```sh
   pre-commit install
   sed -i "s|^INSTALL_PYTHON=.*|INSTALL_PYTHON=''|" .git/hooks/pre-commit .git/hooks/pre-push
   ```
   The `sed` makes the hook find `pre-commit` on PATH (from `guix home`).
   Otherwise it uses the hard-coded python path, and with Guix that python
   cannot import `pre_commit`.

## Rollback

| what | how |
|---|---|
| environment | `guix home roll-back` (or `guix home switch-generation N`) |
| OS image | `sudo rpm-ostree rollback && systemctl reboot`; a pinned old deployment from the boot menu |
| booted an OS without `/gnu` | `bin/legacy-dotfiles.sh restore` (needs no Guix; run from `bash --norc --noprofile`) |
| Guix pin | `channels.scm` from the commit you want |

## Changes

* `git commit` runs the hooks: gitleaks and forbidden files, then `guix home
  build`, `guix lint`, a `guix home container` smoke test, ERT and the Guile
  linter gulie, each only when a staged file concerns it (~45 s together
  with a warm store), and last the
  LOUD flags to read before committing. Without Guix on the machine, add
  `SKIP=guix-home-build,guix-lint,guix-home-container,ert-sem-secrets,kdbx-check,guile-lint`.
* Agents (no staging, `.git` is read-only) run the same hooks over the
  worktree: `bin/sysconfig-check.sh`, or from sem-dev-container
  `run-check --guix volume -- bin/sysconfig-check.sh`.
* Update the pin: edit `channels.scm`. Update a prebuilt binary in the
  channel: `guix refresh -L . -u <package>`.
* Only the human commits, and every commit is signed.

## Rules

* The secrets registry is data: it is only `read`, never `load`/`eval`. Secret
  values are neither in the repo nor in `/gnu/store`.
* One state, one place: everything derivable is generated, not stored
  (wrappers, ssh/git config, `secrets/rotation.org`, accounts.tsv).

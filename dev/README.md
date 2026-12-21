# dev/ — agent sandbox

A sub-project for running coding agents next to this repo without giving
them the host.

**Goal.** Run an agent in a Guix container that imitates this machine
(`guix shell --container` / `guix home container` built from `home/home.scm`),
not in a podman dev container. The agent then sees the same tools,
versions and config as the host, but not the host itself, its secrets, or
other agents' accounts. This is the last migration step; it is not done yet.

**Today.** Agents run in podman containers: the sandbox below, or
sem-dev-container with `--guix volume|host`. They get Guix in one of two
ways: a store of their own in named volumes, or the host's store read-only
plus the daemon socket.

## Contents

| file | what it does |
|---|---|
| `guix-sandbox.sh` | Runs on the host. Starts a rootless podman container from the `dev-claude` image. The repo is mounted at `/cfg` (read-write), `.git` read-only. The Guix store lives in named volumes and survives restarts. Read-only snapshots: `~/.emacs.d`, sem-dev-container, and the repos in `context.list`. Privilege profiles: `--profile nested` (default), `privileged`, `minimal`; the header of the script explains each. |
| `bootstrap-guix.sh` | Runs inside a container. Installs Guix and starts it, idempotently: downloads the official binary tarball, checks its OpenPGP signature against a pinned fingerprint list, then unpacks the store, authorizes substitutes and starts `guix-daemon`. If `CAP_NET_ADMIN` is missing, the daemon runs with `--disable-chroot`. `bin/sysconfig-check.sh` calls it when `SEM_GUIX=volume`. |
| `shim/personality-shim.c` | An `LD_PRELOAD` shim for `guix-daemon`, used when seccomp forbids `personality(ADDR_NO_RANDOMIZE)`. It turns the refusal into a no-op, so builds run with ASLR on. The real fix is a seccomp profile that allows the call. `bootstrap-guix.sh` builds and loads the shim only when it is needed. |
| `context.list` | Repos that the agent sees read-only under `/context/<name>`, one path per line. Only committed state is visible: ignored files such as `.env` never get in. |

## Usage

```sh
dev/guix-sandbox.sh --dry-run          # print the podman command
dev/guix-sandbox.sh                    # agent (claude) in the sandbox
dev/guix-sandbox.sh --shell            # bash instead of the agent
# inside: dev/bootstrap-guix.sh && bin/sysconfig-check.sh
```

## Not here

* Secrets. The container gets no `~/.ssh`, `~/.gnupg` or `~/.config/gh`, and
  no KeePassXC.
* Commits. `.git` is read-only; the human commits on the host and signs.

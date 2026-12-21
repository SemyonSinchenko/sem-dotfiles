#!/usr/bin/env bash
# guix-sandbox.sh — launch the sandbox for a coding agent.
#
# Runs on the HOST. Starts a rootless podman container from the dev-claude
# image (Ubuntu, root inside) in which the agent installs Guix itself and
# does its work. The Guix store lives in named volumes and survives
# restarts.
#
# What the agent sees:
#   /cfg            RW  ~/sysconfig (the agent writes here; memory — /cfg/.agents/memory)
#   /cfg/.git       RO  commits are made only from the host
#   /emacs          RO  snapshot of ~/.emacs.d — COMMITTED state ONLY (git clone)
#   /devc           RO  snapshot of sem-dev-container — committed state only
#   /projects/<n>   RO  snapshots of projects from --project — committed only
#   /context/<n>    RO  snapshots of repositories from $REPO/dev/context.list —
#                       committed only (context for the agent)
#   /root/.claude   RW  ~/.claude-personal (Claude login, as in run-claude)
#
# context.list — one path to a git repository per line, `#` starts a
# comment, `~` is expanded. The name under /context is the path's basename.
#
# What the agent does NOT see: ~/.ssh, ~/.profile, ~/.gnupg, ~/.aws,
# ~/.config/gh, the docker socket, uncommitted and git-ignored files (.env,
# custom.el, etc.).
#
# Privilege profiles (--profile):
#   nested      (default) CAP_SYS_ADMIN + CAP_NET_ADMIN in your user's user
#               namespace, unmask=ALL, seccomp=unconfined, label=disable:
#               needed for guix-daemon chroot builds and for
#               `guix shell --container`:
#                 NET_ADMIN          — bring up lo in the build/container netns;
#                 seccomp=unconfined — personality(ADDR_NO_RANDOMIZE);
#                 label=disable      — mount proc/sysfs (container_t: EACCES).
#               This does not allow escaping your user's privileges; the cost
#               is no SELinux separation between the container and your processes.
#   privileged  rootless --privileged: if nested is not enough. Disables
#               SELinux and seccomp separation within your privileges.
#   minimal     no extra privileges: guix-daemon only with
#               --disable-chroot, `guix shell -C` will most likely not work.
#
# Usage:
#   guix-sandbox.sh [--profile nested|privileged|minimal]
#                   [--project PATH]... [--env NAME[=VALUE]]...
#                   [--shell] [--dry-run] [--reset-store]
#                   [-- ARGS for claude]
#
# Variables: IMAGE, ENGINE, REPO, CACHE, EMACS_SRC, DEVC_SRC, CLAUDE_STATE.

set -euo pipefail

IMAGE=${IMAGE:-localhost/dev-claude:latest}
ENGINE=${ENGINE:-podman}
REPO=${REPO:-$HOME/sysconfig}
CACHE=${CACHE:-$HOME/.cache/guix-sandbox}
EMACS_SRC=${EMACS_SRC:-$HOME/.emacs.d}
DEVC_SRC=${DEVC_SRC:-$HOME/github/sem-dev-container}
CLAUDE_STATE=${CLAUDE_STATE:-$HOME/.claude-personal}
NAME=guix-sandbox
VOL_PREFIX=guix-sandbox

profile=nested
projects=()
envs=()
shell=0
dry=0
reset=0
agent_args=()

die() { echo "guix-sandbox: $*" >&2; exit 1; }

while [ $# -gt 0 ]; do
  case $1 in
    --profile)     profile=${2:?}; shift 2 ;;
    --profile=*)   profile=${1#*=}; shift ;;
    --project)     projects+=("${2:?}"); shift 2 ;;
    --project=*)   projects+=("${1#*=}"); shift ;;
    --env)         envs+=("${2:?}"); shift 2 ;;
    --env=*)       envs+=("${1#*=}"); shift ;;
    --shell)       shell=1; shift ;;
    --dry-run)     dry=1; shift ;;
    --reset-store) reset=1; shift ;;
    -h|--help)     sed -n '2,47p' "$0"; exit 0 ;;
    --)            shift; agent_args=("$@"); break ;;
    *)             die "unknown argument: $1 (see --help)" ;;
  esac
done

case $profile in
  nested)     priv=(--cap-add=SYS_ADMIN --cap-add=NET_ADMIN
                    --security-opt label=disable
                    --security-opt seccomp=unconfined
                    --security-opt unmask=ALL --device /dev/fuse) ;;
  privileged) priv=(--privileged) ;;
  minimal)    priv=() ;;
  *)          die "profile: nested | privileged | minimal" ;;
esac

[ -d "$REPO/.git" ] || die "$REPO is not a git repository (git -C $REPO init)"

# Snapshot of the repository's committed state: git-ignored and
# uncommitted files (secrets, .env, custom.el) don't get inside.
snapshot() {
  local src=$1 dst=$2
  [ -d "$src/.git" ] || die "$src is not a git repository"
  local dirty
  dirty=$(git -C "$src" status --porcelain | wc -l)
  [ "$dirty" -eq 0 ] || echo "guix-sandbox: $src: $dirty uncommitted changes will not be in the snapshot" >&2
  if [ -d "$dst/.git" ]; then
    git -C "$dst" fetch --quiet origin HEAD
    git -C "$dst" reset --quiet --hard FETCH_HEAD
  else
    mkdir -p "$(dirname "$dst")"
    git clone --quiet --no-hardlinks "$src" "$dst"
  fi
}

# .git is read-only: commits are made on the host and signed with your
# key (same policy as in sem-dev-container). The agent prepares a commit
# plan instead.
mounts=(
  -v "$REPO:/cfg:z"
  -v "$REPO/.git:/cfg/.git:ro,z"
  -v "$VOL_PREFIX-gnu:/gnu"
  -v "$VOL_PREFIX-var-guix:/var/guix"
  -v "$VOL_PREFIX-etc-guix:/etc/guix"
  -v "$VOL_PREFIX-root-config-guix:/root/.config/guix"
)

if [ "$dry" -eq 0 ]; then
  snapshot "$EMACS_SRC" "$CACHE/emacs"
  [ -d "$DEVC_SRC/.git" ] && snapshot "$DEVC_SRC" "$CACHE/devc"
fi
mounts+=(-v "$CACHE/emacs:/emacs:ro,z")
[ -d "$DEVC_SRC/.git" ] && mounts+=(-v "$CACHE/devc:/devc:ro,z")

for p in "${projects[@]}"; do
  p=$(realpath "$p")
  n=$(basename "$p")
  [ "$dry" -eq 1 ] || snapshot "$p" "$CACHE/projects/$n"
  mounts+=(-v "$CACHE/projects/$n:/projects/$n:ro,z")
done

if [ -f "$REPO/dev/context.list" ]; then
  while IFS= read -r line || [ -n "$line" ]; do
    line=${line%%#*}
    line=$(printf '%s' "$line" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')
    [ -n "$line" ] || continue
    # shellcheck disable=SC2088  # the tilde is matched literally; we expand it ourselves
    case $line in "~"|"~/"*) line="$HOME${line#\~}" ;; esac
    [ -d "$line/.git" ] || { echo "guix-sandbox: context: $line is not a git repository, skipping" >&2; continue; }
    n=$(basename "$line")
    [ "$dry" -eq 1 ] || snapshot "$line" "$CACHE/context/$n"
    mounts+=(-v "$CACHE/context/$n:/context/$n:ro,z")
  done <"$REPO/dev/context.list"
fi

if [ -d "$CLAUDE_STATE" ]; then
  mounts+=(-v "$CLAUDE_STATE:/root/.claude:z")
else
  echo "guix-sandbox: no $CLAUDE_STATE — Claude will ask to log in inside" >&2
fi

envargs=(-e "GUIX_SANDBOX_PROFILE=$profile")
for e in "${envs[@]}"; do envargs+=(-e "$e"); done   # NAME — the value is taken from the host

if [ "$reset" -eq 1 ]; then
  for v in gnu var-guix etc-guix root-config-guix; do
    if [ "$dry" -eq 1 ]; then echo "$ENGINE volume rm -f $VOL_PREFIX-$v"
    else "$ENGINE" volume rm -f "$VOL_PREFIX-$v" >/dev/null; fi
  done
fi

cmd=("$ENGINE" run --rm -it --replace --name "$NAME"
     --hostname "$NAME" -w /cfg
     "${priv[@]}" "${mounts[@]}" "${envargs[@]}")
if [ "$shell" -eq 1 ]; then
  cmd+=(--entrypoint /bin/bash "$IMAGE" -l)
else
  cmd+=("$IMAGE" claude "${agent_args[@]}")
fi

if [ "$dry" -eq 1 ]; then
  printf '%q ' "${cmd[@]}"; echo
else
  exec "${cmd[@]}"
fi

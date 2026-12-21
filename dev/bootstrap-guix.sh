#!/usr/bin/env bash
# bootstrap-guix.sh — idempotent install/start of Guix in the sandbox.
#
# First run: downloads the official Guix binary tarball from ftp.gnu.org,
# verifies its OpenPGP signature against the official keyring of the Guix
# project on Savannah, unpacks /gnu/store and /var/guix, authorizes the
# substitute servers and starts guix-daemon.
# Subsequent runs (store survives in a named volume): only recreate the
# build users (their /etc/passwd is the container's ephemeral layer),
# the symlinks, and start the daemon.
#
# Why the tarball and not guix-install.sh: the script targets systemd/
# OpenRC/upstart and asks interactive questions; in a container without init
# we only need its steps 1–4. We do them explicitly with the same signature
# check.  Why not apt guix: the Ubuntu package is older and brings its own
# daemon/units.
#
# Variables: GUIX_VERSION (1.5.0), GUIX_DISABLE_CHROOT=1 (force
# --disable-chroot), GUIX_BUILD_USERS (10).
set -euo pipefail

GUIX_VERSION=${GUIX_VERSION:-1.5.0}
NBUILD=${GUIX_BUILD_USERS:-10}
ARCH=x86_64-linux
URL=https://ftp.gnu.org/gnu/guix/guix-binary-$GUIX_VERSION.$ARCH.tar.xz
# Keys: GNU keyring (everyone who uploads to ftp.gnu.org) + a hard-coded list
# of fingerprints — the same as GPG_SIGNING_KEYS in etc/guix-install.sh.
KEYRING_URL=https://ftp.gnu.org/gnu/gnu-keyring.gpg
SIGNING_FPRS=(3CE464558A84FDC69DB40CFB090B11993D9AEBB5   # Ludovic Courtès
              27D586A4F8900854329FF09F1260E46482E63562   # Maxim Cournoyer
              A28BF40C3E551372662D14F741AAE7DCCA3D8351)  # Efraim Flashner
LOG=/var/log/guix-daemon.log
CURRENT=/var/guix/profiles/per-user/root/current-guix

say() { printf 'bootstrap-guix: %s\n' "$*" >&2; }

install_store() {
  if [ -x "$CURRENT/bin/guix" ] && [ -d /gnu/store ] && [ -e /var/guix/db/db.sqlite ]; then
    say "store already present ($(readlink -f "$CURRENT")), skipping install"
    return
  fi
  local tmp; tmp=$(mktemp -d /tmp/guix-bootstrap.XXXXXX)
  trap 'rm -rf "$tmp"' RETURN
  say "downloading $URL"
  curl -fsSL --retry 3 -o "$tmp/guix.tar.xz" "$URL"
  curl -fsSL --retry 3 -o "$tmp/guix.tar.xz.sig" "$URL.sig"
  curl -fsSL --retry 3 -o "$tmp/guix-keyring.gpg" "$KEYRING_URL"
  export GNUPGHOME="$tmp/gnupg"; mkdir -m 700 "$GNUPGHOME"
  gpg --batch --quiet --import "$tmp/guix-keyring.gpg"
  # --status-fd: require VALIDSIG specifically, not just the exit code.
  gpg --batch --status-fd 1 --verify "$tmp/guix.tar.xz.sig" "$tmp/guix.tar.xz" \
      > "$tmp/verify.txt" 2>/dev/null || true
  local fpr ok=0
  fpr=$(awk '$2=="VALIDSIG"{print $NF}' "$tmp/verify.txt")
  for k in "${SIGNING_FPRS[@]}"; do [ "$fpr" = "$k" ] && ok=1; done
  [ "$ok" = 1 ] || { cat "$tmp/verify.txt" >&2; say "SIGNATURE CHECK FAILED (fpr=$fpr)"; exit 1; }
  grep -E 'GOODSIG|VALIDSIG' "$tmp/verify.txt" >&2
  unset GNUPGHOME
  say "unpacking"
  mkdir -p "$tmp/x"
  tar --warning=no-timestamp -xf "$tmp/guix.tar.xz" -C "$tmp/x"
  mkdir -p /gnu /var/guix
  # /gnu and /var/guix are named-volume mount points: move the contents in.
  [ -d /gnu/store ] || mv "$tmp/x/gnu/store" /gnu/store
  cp -a "$tmp/x/var/guix/." /var/guix/
}

build_users() {
  getent group guixbuild >/dev/null || groupadd --system guixbuild
  for i in $(seq -w 1 "$NBUILD"); do
    id "guixbuilder$i" >/dev/null 2>&1 && continue
    useradd -g guixbuild -G guixbuild -d /var/empty -s "$(command -v nologin)" \
            -c "Guix build user $i" --system "guixbuilder$i"
  done
}

links() {
  mkdir -p /root/.config/guix /usr/local/bin /usr/local/share/info
  ln -sfn "$CURRENT" /root/.config/guix/current
  ln -sf /root/.config/guix/current/bin/guix /usr/local/bin/guix
  ln -sf /root/.config/guix/current/bin/guix-daemon /usr/local/bin/guix-daemon
  # locales for guix (otherwise a setlocale warning)
  cat > /etc/profile.d/zz-guix.sh <<'P'
export GUIX_LOCPATH=/var/guix/profiles/per-user/root/guix-profile/lib/locale
[ -d "$GUIX_LOCPATH" ] || export GUIX_LOCPATH=$HOME/.guix-profile/lib/locale
export PATH=/root/.config/guix/current/bin:$PATH
P
}

authorize() {
  local k
  for k in ci.guix.gnu.org bordeaux.guix.gnu.org; do
    local f="$CURRENT/share/guix/$k.pub"
    [ -f "$f" ] || continue
    # guix archive --authorize is idempotent (the ACL is a set)
    "$CURRENT/bin/guix" archive --authorize < "$f"
  done
}

# A live (non-zombie) daemon: the container's PID 1 may not reap zombies.
SHIM_SRC=$(dirname "$(readlink -f "$0")")/shim/personality-shim.c
SHIM=/var/guix/sandbox/personality-shim.so
build_shim() {
  if [ ! -f "$SHIM" ] || [ "$SHIM_SRC" -nt "$SHIM" ]; then
    mkdir -p "$(dirname "$SHIM")"
    # The Guix toolchain comes from substitutes (local builds don't work yet).
    local t
    t=$("$CURRENT/bin/guix" build gcc-toolchain 2>/dev/null | grep -Ev -- '-(static|debug)$' | tail -1)
    "$t/bin/gcc" -shared -fPIC -O2 -o "$SHIM" "$SHIM_SRC" -ldl >&2
  fi
}

daemon_running() { ps -C guix-daemon -o stat= 2>/dev/null | grep -qv '^Z'; }

launch_daemon() {   # $1 — LD_PRELOAD or empty
  rm -f /var/guix/daemon-socket/socket
  GUIX_LOCPATH=$CURRENT/lib/locale LC_ALL=C.UTF-8 LD_PRELOAD=$1 \
    nohup "$CURRENT/bin/guix-daemon" --build-users-group=guixbuild \
    --substitute-urls='https://bordeaux.guix.gnu.org https://ci.guix.gnu.org' \
    "${DAEMON_EXTRA[@]}" >>"$LOG" 2>&1 &
  DAEMON_PID=$!
  for _ in $(seq 1 50); do
    [ -S /var/guix/daemon-socket/socket ] && return; sleep 0.2
  done
  tail "$LOG" >&2; exit 1
}

start_daemon() {
  if daemon_running; then say "guix-daemon already running"; return; fi
  DAEMON_EXTRA=()
  # In podman without CAP_NET_ADMIN in the bounding set, chroot builds fail with
  # "initLoopback: cannot set loopback interface flags".
  # Auto-detect: bit 12 (CAP_NET_ADMIN) in CapBnd.
  if [ -z "${GUIX_DISABLE_CHROOT:-}" ]; then
    local bnd; bnd=$(awk '/^CapBnd/{print $2}' /proc/self/status)
    if (( (16#$bnd >> 12) & 1 )); then GUIX_DISABLE_CHROOT=0; else GUIX_DISABLE_CHROOT=1; fi
  fi
  [ "$GUIX_DISABLE_CHROOT" = 1 ] && DAEMON_EXTRA+=(--disable-chroot)
  # podman's default seccomp profile forbids personality(ADDR_NO_RANDOMIZE):
  # without the shim every local build fails in phase setPersonality.
  local preload=
  if ! python3 -c 'import ctypes,sys; l=ctypes.CDLL(None); c=l.personality(0xffffffff); sys.exit(l.personality(c|0x0040000)==-1)' 2>/dev/null; then
    if [ ! -f "$SHIM" ] || [ "$SHIM_SRC" -nt "$SHIM" ]; then
      launch_daemon ""        # daemon without the shim: only to fetch the toolchain
      build_shim
      kill "$DAEMON_PID"; wait "$DAEMON_PID" 2>/dev/null || true
    fi
    preload=$SHIM
    say "seccomp blocks personality(): LD_PRELOAD=$preload"
  fi
  say "starting guix-daemon ${DAEMON_EXTRA[*]}"
  launch_daemon "$preload"
}

install_store
build_users
links
authorize
start_daemon
say "done: $("$CURRENT/bin/guix" --version | head -1)"

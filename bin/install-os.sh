#!/usr/bin/env bash
# bin/install-os.sh — Guix on Fedora Silverblue 45 via a derived image.
#
# RUN BY THE HUMAN, first in a VM, then on the host.
# Idempotent: each phase checks whether it is already done and skips itself.
# --dry-run prints the commands without changing anything.
#
#   bin/install-os.sh [--dry-run] <phase>
#
# Phases (in order; reboot between rebase/upgrade/rollback):
#   preflight   version, SELinux, free space on /var, whether /gnu exists
#   build       podman build of the image from os/Containerfile (localhost/sem-silverblue:45);
#               BUILD_NETWORK=host if DNS fails inside the build
#   rebase      rpm-ostree rebase onto the local image  → reboot
#   verify      first-boot ran, daemon alive, guix build hello, gc --verify, AVC
#   upgrade     rebuild the image on a fresh base, rpm-ostree upgrade → reboot → verify
#   rollback    rpm-ostree rollback → reboot → verify
#   status      what has been done (phase journal)
#
# Full rollback: `rpm-ostree rollback && systemctl reboot` (or rebase onto
# fedora:fedora/45/x86_64/silverblue); /var/gnu and /var/guix can be removed
# after the rollback: `sudo rm -rf /var/gnu /var/guix /etc/guix`.
set -euo pipefail

REPO=$(cd "$(dirname "$0")/.." && pwd)
IMAGE=${IMAGE:-localhost/sem-silverblue:45}
REF="ostree-unverified-image:containers-storage:$IMAGE"
STATE=${STATE:-/var/lib/sem-install-os}
LOG=$STATE/phases.log
dry=0

say()  { printf '\n[install-os] %s\n' "$*"; }
die()  { printf '[install-os] ERROR: %s\n' "$*" >&2; exit 1; }
run()  { if [ "$dry" = 1 ]; then printf '  $ %s\n' "$*"; else printf '  $ %s\n' "$*"; "$@"; fi; }
srun() { run sudo "$@"; }
mark() { [ "$dry" = 1 ] && return; sudo mkdir -p "$STATE"; echo "$(date -Is) $1 ${2:-ok}" | sudo tee -a "$LOG" >/dev/null; }
done_() { [ -f "$LOG" ] && grep -q " $1 ok$" "$LOG"; }
booted_image() { rpm-ostree status --booted --json 2>/dev/null \
                   | python3 -c 'import json,sys; d=json.load(sys.stdin)["deployments"][0]; print(d.get("container-image-reference",""))' 2>/dev/null || true; }

preflight() {
  say "preflight"
  . /etc/os-release
  [ "${VARIANT_ID:-}" = silverblue ] || die "not Silverblue: ${VARIANT_ID:-?}"
  [ "$VERSION_ID" = 45 ] || echo "  warning: Fedora $VERSION_ID, the script was written for 45"
  echo "  SELinux: $(getenforce)"; [ "$(getenforce)" = Enforcing ] || echo "  warning: not Enforcing — the SELinux check will be incomplete"
  echo "  /var: $(df -h --output=avail /var | tail -1) free (store needs 20–40 GB)"
  [ -e /gnu ] && echo "  /gnu already exists: $(stat -c %F /gnu)"
  command -v podman >/dev/null || die "podman not found"
  echo "  booted: $(booted_image || true)"
  mark preflight
}

build() {
  say "build: $IMAGE from $REPO/os/Containerfile"
  ls "$REPO"/os/local-rpms/*.rpm >/dev/null 2>&1 || echo "  (os/local-rpms is empty — skipping the cnijfilter2 layer)"
  # rootful podman: rpm-ostree reads root's containers-storage (GUESSED:
  # rpm-ostree can't see the user's rootless storage).
  # BUILD_NETWORK=host: RUN steps use the host network (when DNS does not
  # work in podman's bridge network, e.g. with a VPN or systemd-resolved).
  srun podman build --pull=always ${BUILD_NETWORK:+--network="$BUILD_NETWORK"} \
       -t "$IMAGE" -f "$REPO/os/Containerfile" "$REPO/os"
  mark build
}

rebase() {
  if [ "$(booted_image)" = "$REF" ]; then say "rebase: already booted into $REF"; mark rebase; return; fi
  say "rebase → $REF (reboot afterwards)"
  srun rpm-ostree rebase "$REF"
  mark rebase staged
  echo "  next: systemctl reboot, then: $0 verify"
}

verify() {
  say "verify"
  [ "$dry" = 1 ] || [ "$(booted_image)" = "$REF" ] || die "not booted into $REF — rebase and reboot first"
  # rc=3 when first-boot was skipped by its condition (every boot after the first)
  run systemctl --no-pager status gnu.mount gnu-store.mount guix-first-boot.service guix-daemon.service || true
  run findmnt /gnu
  run findmnt /gnu/store
  run sudo systemctl is-active guix-daemon.service
  run guix --version
  run guix build hello
  if [ "$dry" = 1 ]; then run '$(guix build hello)/bin/hello'
  else run "$(guix build hello | tail -1)/bin/hello"; fi
  # sudo: secure_path lacks guix — use the full path
  run sudo "$(command -v guix)" gc --verify=contents
  say "AVCs for guix-daemon since boot (expected: none):"
  run sudo ausearch -m avc -ts boot -c guix-daemon || true   # rc=1 = <no matches>
  run sudo ausearch -m avc -ts boot -se guix_daemon_t || true
  run getenforce
  mark "verify-$(rpm-ostree status --booted --json 2>/dev/null | python3 -c 'import json,sys; print(json.load(sys.stdin)["deployments"][0]["checksum"][:12])' 2>/dev/null || echo dry)"
}

upgrade() {
  say "upgrade: fresh base → rebuild → rpm-ostree upgrade (then reboot and verify)"
  build
  srun rpm-ostree upgrade
  mark upgrade staged
  echo "  next: systemctl reboot, then: $0 verify"
}

rollback() {
  say "rollback (then reboot and verify: the store in /var is shared, guix must work in the old deployment too)"
  srun rpm-ostree rollback
  mark rollback staged
  echo "  next: systemctl reboot, then: $0 verify"
}

status() { say "phase journal ($LOG)"; [ -f "$LOG" ] && cat "$LOG" || echo "  empty"; rpm-ostree status 2>/dev/null | head -20 || true; }

[ "${1:-}" = --dry-run ] && { dry=1; shift; }
case ${1:-} in
  preflight|build|rebase|verify|upgrade|rollback|status) "$1" ;;
  *) sed -n '2,21p' "$0"; exit 2 ;;
esac

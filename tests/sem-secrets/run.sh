#!/usr/bin/env bash
# ERT for sem-secrets.el (Emacs from the Guix pin and the container's Emacs).
# tests/sem-secrets/run.sh   (called from bin/sysconfig-check.sh)
set -u
. /etc/profile.d/zz-guix.sh
cd "$(dirname "$0")/../.."
EL="$PWD/sem/packages/aux-files/emacs"; T="$PWD/tests/sem-secrets"
SSH=$(guix time-machine -C channels.scm -- build openssh 2>/dev/null | tail -1)
EMACS=$(guix time-machine -C channels.scm -- build emacs-pgtk 2>/dev/null | grep -E -- '-emacs-pgtk-[0-9.]+$' | tail -1)
rc=0
for e in "$EMACS/bin/emacs" /usr/bin/emacs; do
  [ -x "$e" ] || { echo "(no $e -- skipping)"; continue; }
  printf '\n===== %s (%s)\n' "$e" "$($e --batch --eval '(princ emacs-version)')"
  env -i HOME=/tmp/sem-secrets-test-home TMPDIR=/tmp PATH="$SSH/bin:/usr/bin:/bin" \
    "$e" -Q --batch -L "$EL" -L "$T" -l sem-secrets-tests \
    --eval '(setq sem-secrets-ssh-keygen "ssh-keygen")' \
    -f ert-run-tests-batch-and-exit 2>&1 | grep -vE "^\s*$"
  r=${PIPESTATUS[0]}; echo "rc=$r"; [ "$r" = 0 ] || rc=1
done
echo "--- byte-compile without warnings"
"$EMACS/bin/emacs" -Q --batch --eval '(setq byte-compile-error-on-warn t)' \
  -f batch-byte-compile "$EL/sem-secrets.el" && echo "byte-compile: ok" || rc=1; rm -f "$EL/sem-secrets.elc"
exit $rc

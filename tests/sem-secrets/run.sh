#!/usr/bin/env bash
# ERT for sem-secrets.el (Emacs from the Guix pin and the container's Emacs).
# tests/sem-secrets/run.sh   (called from bin/sysconfig-check.sh)
set -u
. /etc/profile.d/zz-guix.sh
cd "$(dirname "$0")/../.."
EL="$PWD/sem/packages/aux-files/emacs"; T="$PWD/tests/sem-secrets"
G=(guix time-machine -C channels.scm --)
SSH=$("${G[@]}" build openssh 2>/dev/null | tail -1)
EMACS=$("${G[@]}" build emacs-pgtk 2>/dev/null | grep -E -- '-emacs-pgtk-[0-9.]+$' | tail -1)
# The stubs need wc, tr, grep: a Guix isolation has no /usr/bin.
TOOLS=$("${G[@]}" shell coreutils grep -- sh -c 'echo "$PATH"' 2>/dev/null)
rc=0
for e in "$EMACS/bin/emacs" /usr/bin/emacs; do
  [ -x "$e" ] || { echo "(no $e -- skipping)"; continue; }
  printf '\n===== %s (%s)\n' "$e" "$($e --batch --eval '(princ emacs-version)')"
  env -i HOME=/tmp/sem-secrets-test-home TMPDIR=/tmp PATH="$SSH/bin:$TOOLS:/usr/bin:/bin" \
    "$e" -Q --batch -L "$EL" -L "$T" -l sem-secrets-tests \
    --eval '(setq sem-secrets-ssh-keygen "ssh-keygen")' \
    -f ert-run-tests-batch-and-exit 2>&1 | grep -vE "^\s*$"
  r=${PIPESTATUS[0]}; echo "rc=$r"; [ "$r" = 0 ] || rc=1
done
echo "--- Secret Service writer over D-Bus (throwaway gnome-keyring)"
kr=$(mktemp -d /tmp/sem-secrets-keyring-XXXXXX); mkdir -p "$kr/.cache"
# HOME changes only inside the shell: guix time-machine keeps its cache there.
"${G[@]}" shell dbus gnome-keyring coreutils sed grep -- \
  env HOME="$kr" XDG_DATA_HOME="$kr/data" XDG_RUNTIME_DIR="$kr" SEM_SECRETS_TEST_DBUS=1 \
      EMACS="$EMACS/bin/emacs" EL="$EL" T="$T" dbus-run-session -- sh -c '
    eval "$(printf pw | gnome-keyring-daemon --unlock --components=secrets | sed "s/^/export /")"
    "$EMACS" -Q --batch -L "$EL" -L "$T" -l sem-secrets-tests \
      --eval "(ert-run-tests-batch-and-exit (quote secrets-test-ss-store-dbus))"' \
  2>&1 | grep -E "passed|skipped|FAILED|Ran |rror"
r=${PIPESTATUS[0]}; echo "rc=$r"; [ "$r" = 0 ] || rc=1
rm -rf "$kr"
echo "--- byte-compile without warnings"
"$EMACS/bin/emacs" -Q --batch --eval '(setq byte-compile-error-on-warn t)' \
  -f batch-byte-compile "$EL/sem-secrets.el" && echo "byte-compile: ok" || rc=1; rm -f "$EL/sem-secrets.elc"
exit $rc

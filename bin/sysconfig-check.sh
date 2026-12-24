#!/usr/bin/env bash
# sysconfig-check.sh — checks for a change, for both the agent and the human.
#
#   bin/sysconfig-check.sh            all checks over the whole worktree
#   bin/sysconfig-check.sh STEP [FILE…]   one step; the pre-commit hooks call this
#   run-check --guix volume -- bin/sysconfig-check.sh   from sem-dev-container
#
# Every step is a pre-commit hook (.pre-commit-config.yaml). On the host it
# runs at `git commit`, and only if a staged file concerns it. Without a
# STEP, the script runs every hook of stage `manual` over the non-ignored
# worktree files. That is how an agent checks a change: it cannot stage,
# because .git is read-only.
#
# Steps, with times for a warm store (measured in a dev container):
#   build      guix home build                                    ~7 s
#   lint       guix lint of the sem channel, offline              ~11 s
#   container  guix home container smoke test                     ~10 s
#   ert        ERT for sem-secrets.el (tests/sem-secrets/run.sh)  ~4 s
#   agentrun   agents/sem-agent-run: tests/agent-run (a throwaway keyring);
#              agents/github-ro-mcp: tests/github-ro-mcp (a fake MCP server,
#              and the pinned github-mcp-server for read-only)
#   kdbx       bin/sem-kdbx-check: its tests on a throwaway KDBX, and
#              its reader over secrets/registry.sexp              ~10 s
#   audit      the babashka scripts: bin/sem-audit (tests/audit) and
#              bin/sem-aws-session (tests/aws-session, a fake aws) ~4 s
#   gulie      Guile linter (.gulie.sexp, bin/gulie-run) over the
#              given modules, or all of them           ~1 s + 0.3 s/file
#   flags      LOUD flags: changes the human must read by eye.
#              Never fails, unless SEM_CHECK_STRICT=1 (then exit 3).
#     * secrets/, sem/secrets/, home/secrets.scm, agents/: the registry
#       and everything generated from it;
#     * added activation code in home/ and sem/services/: it runs on the
#       host at reconfigure;
#     * new URLs in recipes, lock files, services and os/;
#     * os/: the OS image, code that runs as root on the host;
#     * hooks and secret-scanning rules: code that runs on the host at
#       commit, or a weakened check.
# A change to channels.scm or to a recipe rebuilds what it touches. That
# takes minutes, the same work `guix home reconfigure` would do anyway.
#
# Guix: SEM_GUIX=volume (own daemon, dev/bootstrap-guix.sh); SEM_GUIX=host
# (SEM_GUIX_CLIENT talks to the host daemon); otherwise guix on PATH.
# Flags compare FILEs (default: all non-ignored files) with HEAD, or with
# SEM_CHECK_BASE=REV; on the first commit there is nothing to compare.
# .git is read, never written.
set -uo pipefail
cd "$(dirname "$0")/.."

case ${1:-} in -h|--help) sed -n '2,40p' "$0"; exit 0 ;; esac

# --- Guix: through the pin, from the right daemon
case ${SEM_GUIX:-} in
  volume)
    if ! [ -S /var/guix/daemon-socket/socket ] || ! pgrep -x guix-daemon >/dev/null; then
      dev/bootstrap-guix.sh >&2 || { echo "sysconfig-check: bootstrap-guix did not start the daemon" >&2; exit 1; }
    fi ;;
  host)
    guix() { "${SEM_GUIX_CLIENT:?}" "$@"; } ;;
esac
[ -f /etc/profile.d/zz-guix.sh ] && [ "${SEM_GUIX:-}" != host ] && . /etc/profile.d/zz-guix.sh
# No offloading (see os/files/profile.d/zz-guix.sh); here too for an image
# older than that file, and for `git commit` from a non-login session.
case " ${GUIX_BUILD_OPTIONS:-} " in
  *" --no-offload "*) ;;
  *) export GUIX_BUILD_OPTIONS="${GUIX_BUILD_OPTIONS:+$GUIX_BUILD_OPTIONS }--no-offload" ;;
esac
have_guix() {
  [ "${SEM_GUIX:-}" = host ] || command -v guix >/dev/null && return 0
  echo "sysconfig-check: guix not found. To commit without the Guix checks:" >&2
  echo "  SKIP=guix-home-build,guix-lint,guix-home-container,ert-sem-secrets,kdbx-check,agent-run,audit,guile-lint git commit …" >&2
  return 1
}
G=(guix time-machine -C channels.scm --)
quiet() { grep -avE "channel: unbound variable|^hint: Did you forget|^channels\)'\?$|^$"; }

step_build() {
  have_guix || return 1
  local h
  h=$("${G[@]}" home build -L "$PWD" home/home.scm 2> >(quiet | tail -20 >&2) | tail -1)
  [ -n "$h" ] && echo "home build: $h"
}

step_lint() {
  have_guix || return 1
  # input-labels: a false positive on the common idiom (list gcc "lib")
  # (label "gcc" vs. name "gcc:lib").
  local out n
  out=$("${G[@]}" lint -n -x input-labels -L "$PWD" -f sem/packages/*.scm 2>&1 | quiet)
  # "breaks from alphabetical order" is a style rule for (gnu packages …)
  # modules; it doesn't apply to a channel split into topical files.
  out=$(printf '%s\n' "$out" | grep -v 'breaks from alphabetical order')
  n=$(printf '%s\n' "$out" | grep -cE '^[^ ]+\.scm:[0-9]+:[0-9]+: ' || true)
  [ "$n" = 0 ] && return 0
  printf '%s\n' "$out" | tail -40; echo "lint: $n warnings"; return 1
}

step_container() {
  have_guix || return 1
  # The repo is visible inside: ~/.emacs.d → <repo>/emacs (out of store).
  local out
  out=$("${G[@]}" home container -L "$PWD" home/home.scm --expose="$PWD" -- \
          bash --login -c 'command -v emacs-desktop && command -v emacsclient && readlink ~/.emacs.d && test -x ~/.local/lib/sem-secrets/bin/emacs-desktop && echo SMOKE-OK' 2>&1 | quiet)
  printf '%s\n' "$out" | grep -q SMOKE-OK && return 0
  printf '%s\n' "$out" | tail -8; return 1
}

step_ert() {
  local out rc
  out=$(tests/sem-secrets/run.sh 2>&1); rc=$?
  [ "$rc" = 0 ] || printf '%s\n' "$out" | grep -E "=====|Ran |FAILED|byte-compile|^rc=|error"
  return $rc
}

step_kdbx() {
  have_guix || return 1
  local out rc
  out=$("${G[@]}" shell python python-pykeepass -- sh -c \
        'python3 -I tests/kdbx-check/test_sem_kdbx_check.py && python3 -I bin/sem-kdbx-check list >/dev/null' 2>&1); rc=$?
  [ "$rc" = 0 ] || printf '%s\n' "$out" | quiet | tail -25
  return $rc
}

step_agentrun() {
  have_guix || return 1
  # Unit tests, plus a launch over a throwaway gnome-keyring Secret Service.
  # tests/github-ro-mcp also runs the pinned github-mcp-server itself, to
  # prove that its --read-only and annotations hide every write tool.
  local out rc gms
  gms=$("${G[@]}" build -L "$PWD" -e '(@ (sem packages binaries) github-mcp-server-bin)' 2>/dev/null | tail -1)
  [ -x "$gms/bin/github-mcp-server" ] || { echo "agentrun: github-mcp-server-bin did not build" >&2; return 1; }
  out=$(GITHUB_MCP_SERVER="$gms/bin/github-mcp-server" \
        "${G[@]}" shell python python-secretstorage dbus gnome-keyring openssh -- \
        sh -c 'python3 -I -m unittest discover -s tests/agent-run &&
               python3 -I -m unittest discover -s tests/github-ro-mcp' 2>&1); rc=$?
  [ "$rc" = 0 ] || printf '%s\n' "$out" | quiet | tail -25
  return $rc
}

step_audit() {
  have_guix || return 1
  local bb out rc
  bb=$("${G[@]}" build -L "$PWD" -e '(@ (sem packages binaries) babashka-bin)' 2>/dev/null | tail -1)
  [ -x "$bb/bin/bb" ] || { echo "audit: babashka-bin did not build" >&2; return 1; }
  out=$(PATH="$bb/bin:$PATH" bb tests/audit/sem_audit_test.clj 2>&1 \
        && PATH="$bb/bin:$PATH" bb tests/aws-session/sem_aws_session_test.clj 2>&1); rc=$?
  [ "$rc" = 0 ] || printf '%s\n' "$out" | tail -25
  return $rc
}

step_gulie() {
  have_guix || return 1
  # Modules are checked as given. Any other FILE (the config, the runner,
  # the package recipe, the pin) means: check every module.
  local mods=() f gl
  for f in "$@"; do
    [[ $f =~ ^(sem|home|agents)/.*\.scm$ ]] && mods+=("$f") || { mods=(); break; }
  done
  [ ${#mods[@]} -gt 0 ] || mapfile -t mods < <(git ls-files -co --exclude-standard -- 'sem/*.scm' 'home/*.scm' 'agents/*.scm')
  gl=$("${G[@]}" build -L "$PWD" -e '(@ (sem packages devtools) gulie)' 2> >(quiet | tail -20 >&2) | tail -1)
  [ -d "$gl" ] || { echo "gulie: package build failed"; return 1; }
  "${G[@]}" repl -L "$PWD" -L "$gl/share/guile/site/3.0" -- \
    bin/gulie-run --output compact -- "${mods[@]}" 2> >(quiet >&2)
}

step_flags() {
  local base=${SEM_CHECK_BASE:-HEAD} files=("$@") changed f
  [ ${#files[@]} -gt 0 ] || mapfile -t files < <(git ls-files -co --exclude-standard)
  if ! git rev-parse -q --verify "$base^{commit}" >/dev/null; then
    echo "(no flags: no $base to compare with — first commit, ${#files[@]} new files)"
    return 0
  fi
  # Files that differ from the base (at commit time: what is staged) or are new.
  changed=$(git diff --name-only "$base" -- "${files[@]}" 2>/dev/null
            for f in "${files[@]}"; do git cat-file -e "$base:$f" 2>/dev/null || echo "$f"; done)
  changed=$(printf '%s\n' "$changed" | sed '/^$/d' | sort -u)
  added() {  # "path:line: text" for each added line in changed files matching ERE $1
    local f
    for f in $(printf '%s\n' "$changed" | grep -E "$1"); do
      [ -f "$f" ] || continue
      if git cat-file -e "$base:$f" 2>/dev/null; then
        git diff -U0 "$base" -- "$f" | awk -v f="$f" '
          /^@@/ { split($3, a, ","); n = substr(a[1], 2) + 0; next }
          /^\+\+\+/ { next }
          /^\+/ { print f ":" n ": " substr($0, 2); n++ }'
      else awk -v f="$f" '{ print f ":" NR ": " $0 }' "$f"; fi
    done
  }
  local flags=0
  flag() { flags=$((flags+1)); printf '\n!!!!!!!! %s\n' "$1"; printf '%s\n' "$2" | sed 's/^/!!   /' | head -40; }
  local s a u l o h
  s=$(printf '%s\n' "$changed" | grep -E '^(secrets/|sem/secrets/|home/secrets\.scm$|agents/)' || true)
  [ -n "$s" ] && flag "SECRETS: the registry or something generated from it changed" "$s"
  a=$(added '^(sem/services|home)/.*\.scm$' \
        | grep -E '^[^:]+:[0-9]+: .*(#~|home-activation-service-type|system\*|\binvoke\b|open-pipe)' \
        | grep -v 'use-module' || true)
  [ -n "$a" ] && flag "ACTIVATION: added code in gexps (runs on the host at reconfigure)" "$a"
  # New URLs in code; lock files pin every URL by hash, so only their hosts.
  u=$(added '^(sem/(packages|services)/|home/|os/)' | grep -v '^sem/packages/lock/' \
        | awk -F': ' '{ while (match($0, /https?:\/\/[^" )>'"'"']+/)) {
                          print $1 ": " substr($0, RSTART, RLENGTH); $0 = substr($0, RSTART + RLENGTH) } }' \
        | sed -E 's/:[0-9]+: /: /' | sort -u || true)
  l=$(added '^sem/packages/lock/' | grep -oE 'https?://[^/" ]+' | sort | uniq -c \
        | awk '{ print "lock files: " $1 " URL(s) at " $2 }' || true)
  u=$(printf '%s\n%s\n' "$u" "$l" | sed '/^$/d')
  [ -n "$u" ] && flag "DOWNLOADS: new URLs" "$u"
  o=$(printf '%s\n' "$changed" | grep -E '^os/' || true)
  [ -n "$o" ] && flag "OS IMAGE: runs as root on the host (first boot, units, SELinux, repos)" "$o"
  h=$(printf '%s\n' "$changed" | grep -E '^(\.pre-commit-config\.yaml|\.gitleaks\.toml|\.gitleaksignore|\.gitignore|\.gulie\.sexp|bin/gitleaks-worktree\.sh|bin/sysconfig-check\.sh|bin/gulie-run|sem/packages/devtools\.scm|tests/sem-secrets/run\.sh)$' || true)
  [ -n "$h" ] && flag "HOOKS: checks that run on the host at commit (weakening them lets a leak through)" "$h"
  if [ "$flags" = 0 ]; then echo "(no flags)"; return 0; fi
  echo; echo "flags: $flags — read these changes before committing"
  [ "${SEM_CHECK_STRICT:-0}" = 1 ] && return 3
  return 0
}

# --- one step (pre-commit hook)
if [ $# -gt 0 ]; then
  s=$1; shift
  case $s in
    build|lint|container|ert|kdbx|agentrun|audit|gulie|flags) "step_$s" "$@"; exit $? ;;
    *) echo "sysconfig-check: unknown step $s (build|lint|container|ert|kdbx|agentrun|audit|gulie|flags)" >&2; exit 2 ;;
  esac
fi

# --- everything: all hooks of stage manual over the worktree
mapfile -d '' files < <(git ls-files -co --exclude-standard -z)
if command -v pre-commit >/dev/null && command -v gitleaks >/dev/null; then
  pre-commit run --hook-stage manual --files "${files[@]}"
else
  have_guix || exit 1
  "${G[@]}" shell -L "$PWD" gitleaks-bin pre-commit -- \
    pre-commit run --hook-stage manual --files "${files[@]}"
fi

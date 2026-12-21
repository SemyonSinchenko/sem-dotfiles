#!/usr/bin/env bash
# gitleaks-worktree.sh — gitleaks over worktree files (without committing).
#
# The gitleaks-worktree hook (stage manual) in .pre-commit-config.yaml:
#   pre-commit run --hook-stage manual --files $(git ls-files -co --exclude-standard)
#
# `gitleaks dir` takes a single path and doesn't read .gitignore, and running
# it per file costs ~0.3 s.  So the given files are copied into a temporary
# directory with their paths preserved (rules with path = '^secrets/…' still
# work), and gitleaks scans it in one run.  Output uses --redact.
set -euo pipefail
root=$(git rev-parse --show-toplevel)
cd "$root"
[ $# -gt 0 ] || exit 0
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cp --parents -- "$@" "$tmp"/
cd "$tmp"
gitleaks dir . --config "$root/.gitleaks.toml" --gitleaks-ignore-path "$root" \
  --redact --no-banner --verbose

#!/usr/bin/env bash
# legacy-dotfiles.sh — back up and restore pre-Guix dotfiles. Works WITHOUT Guix.
#
# Why: ~ is shared by every ostree deployment. After `guix home reconfigure`,
# ~/.bashrc & co. are symlinks into /gnu/store. Booting the pinned "old"
# deployment (no /gnu) leaves them dangling: no shell config, broken PATH.
#
#   backup            copy current dotfiles to ~/.local/share/legacy-dotfiles/<date>/
#                     (+ MANIFEST.tsv). Store symlinks are NOT copied (not legacy).
#   restore [DIR]     every path from the backup that is now a symlink into
#                     /gnu/store is replaced by the backed-up copy. Nothing else
#                     is touched. Idempotent. DIR defaults to the newest backup.
#   retire            after `guix home reconfigure`: remove legacy files that are
#                     NOT managed by guix home but shadow its files (~/.gitconfig
#                     beats ~/.config/git/config). Only if the newest full backup
#                     has an identical copy. `restore` brings them back.
#   status            what points into /gnu/store, what is a regular file.
# Store links with no legacy copy (e.g. ~/.bash_profile, ~/.guix-home) are left
# alone: dangling ones are harmless (bash skips unreadable startup files).
#
# Paths: those home/*.scm owns (home-bash, home-files, xdg-configuration,
# systemd, secrets.scm). Extra paths: LEGACY_DOTFILES_EXTRA="a b" (relative to ~).
# Messages are English on purpose (may run from a TTY without locale).
set -euo pipefail

BASE="${LEGACY_DOTFILES_DIR:-$HOME/.local/share/legacy-dotfiles}"
STORE_PREFIX=/gnu/store/

PATHS=(
  .bashrc .profile .bash_profile .bash_login .bash_logout
  .gitconfig .ssh/config
  .config/git .config/ghostty .config/atuin .config/fontconfig
  .config/sem-dev-container .config/Nextcloud/nextcloud.cfg
  .config/systemd/user .config/containers/systemd .config/environment.d
  .guix-home
)
# Legacy files that shadow guix-managed ones (see `retire`).
SHADOWING=(.gitconfig)
# shellcheck disable=SC2206
[[ -n "${LEGACY_DOTFILES_EXTRA:-}" ]] && PATHS+=(${LEGACY_DOTFILES_EXTRA})

die() { echo "legacy-dotfiles: $*" >&2; exit 1; }

is_store_link() {  # $1 absolute path
  [[ -L "$1" ]] && [[ "$(readlink "$1")" == "$STORE_PREFIX"* ]]
}

kind() {  # $1 absolute path -> store|symlink|dir|file|absent
  if is_store_link "$1"; then echo store
  elif [[ -L "$1" ]]; then echo symlink
  elif [[ -d "$1" ]]; then echo dir
  elif [[ -e "$1" ]]; then echo file
  else echo absent
  fi
}

# Walk a top-level path, print relative paths of every leaf (file/symlink),
# not descending into store symlinks.
leaves() {  # $1 relative path
  local p="$HOME/$1"
  if [[ -d "$p" && ! -L "$p" ]]; then
    (cd "$HOME" && find "$1" \( -type f -o -type l \) -print | LC_ALL=C sort)
  else
    printf '%s\n' "$1"
  fi
}

cmd_backup() {
  local dest i=0; dest="$BASE/$(date +%Y%m%d-%H%M%S)"
  while [[ -e "$dest" ]]; do i=$((i+1)); dest="${dest%.*}.$i"; done
  mkdir -p "$dest/files"
  chmod 700 "$BASE" "$dest"
  local man="$dest/MANIFEST.tsv" rel k n=0 skipped=0
  printf '# path\tkind\tsha256\tmode\n' >"$man"
  for top in "${PATHS[@]}"; do
    while IFS= read -r rel; do
      [[ -n "$rel" ]] || continue
      k=$(kind "$HOME/$rel")
      case "$k" in
        absent) printf '%s\tabsent\t-\t-\n' "$rel" >>"$man" ;;
        store)  printf '%s\tstore\t-\t-\n' "$rel" >>"$man"
                echo "skip (already a store link, not legacy): ~/$rel" >&2
                skipped=$((skipped+1)) ;;
        symlink) mkdir -p "$dest/files/$(dirname "$rel")"
                 cp -P "$HOME/$rel" "$dest/files/$rel"
                 printf '%s\tsymlink\t%s\t-\n' "$rel" "$(readlink "$HOME/$rel")" >>"$man"
                 n=$((n+1)) ;;
        file)   mkdir -p "$dest/files/$(dirname "$rel")"
                cp -p "$HOME/$rel" "$dest/files/$rel"
                printf '%s\tfile\t%s\t%s\n' "$rel" \
                  "$(sha256sum "$HOME/$rel" | cut -d' ' -f1)" \
                  "$(stat -c %a "$HOME/$rel")" >>"$man"
                n=$((n+1)) ;;
      esac
    done < <(leaves "$top")
  done
  echo "backup: $n entries saved, $skipped store links skipped -> $dest"
  if ((skipped > 0)); then
    touch "$dest/PARTIAL"   # restore without DIR never picks a partial backup
    echo "WARNING: $skipped path(s) already in store; backup marked PARTIAL." >&2
    echo "         Run backup BEFORE the first guix home reconfigure." >&2
  fi
}

latest() {
  local d c; d=""
  for c in "$BASE"/*/; do
    [[ -f "$c/MANIFEST.tsv" && ! -e "$c/PARTIAL" ]] && d="$c"
  done
  [[ -n "$d" ]] || die "no backup in $BASE"
  echo "${d%/}"
}

cmd_restore() {
  local src="${1:-$(latest)}" man rel k sum mode target fixed=0
  man="$src/MANIFEST.tsv"
  [[ -f "$man" ]] || die "no manifest: $man"
  echo "restore from $src"
  while IFS=$'\t' read -r rel k sum mode; do
    [[ "$rel" == \#* || -z "$rel" ]] && continue
    [[ "$k" == file || "$k" == symlink ]] || continue
    : "$sum" "$mode"
    target="$HOME/$rel"
    # a parent directory may itself be a store link (whole dir managed by guix)
    local parent; parent=$(dirname "$rel")
    while [[ "$parent" != . ]]; do
      if is_store_link "$HOME/$parent"; then
        rm -f "$HOME/$parent"; mkdir -p "$HOME/$parent"
        echo "  dir  ~/$parent (was store link -> real dir)"
      fi
      parent=$(dirname "$parent")
    done
    if is_store_link "$target" || [[ ! -e "$target" && ! -L "$target" ]]; then
      mkdir -p "$(dirname "$target")"
      rm -f "$target"
      cp -P -p "$src/files/$rel" "$target"
      echo "  restored ~/$rel"
      fixed=$((fixed+1))
    fi
  done <"$man"
  echo "restore: $fixed path(s) restored; other files untouched"
  local left; left=$(store_links | wc -l)
  ((left == 0)) || { echo "still pointing into /gnu/store (no legacy copy, left as is):"; store_links | sed 's/^/  ~\//'; }
}

cmd_retire() {
  local src rel sum have n=0
  src=$(latest); [[ -f "$src/MANIFEST.tsv" ]] || die "no manifest in $src"
  for rel in "${SHADOWING[@]}"; do
    [[ -f "$HOME/$rel" && ! -L "$HOME/$rel" ]] || continue
    sum=$(awk -F'\t' -v p="$rel" '$1==p && $2=="file"{print $3}' "$src/MANIFEST.tsv")
    have=$(sha256sum "$HOME/$rel" | cut -d' ' -f1)
    if [[ -z "$sum" || "$sum" != "$have" ]]; then
      echo "keep ~/$rel: not in backup $src or changed since (run backup first)" >&2
      continue
    fi
    rm -f "$HOME/$rel"; echo "  retired ~/$rel (copy: $src/files/$rel)"; n=$((n+1))
  done
  echo "retire: $n file(s) removed; 'restore' puts them back"
}

store_links() {  # relative paths of store symlinks among PATHS (recursive)
  local top rel
  for top in "${PATHS[@]}"; do
    if is_store_link "$HOME/$top"; then echo "$top"; continue; fi
    [[ -d "$HOME/$top" ]] || continue
    while IFS= read -r rel; do
      is_store_link "$HOME/$rel" && echo "$rel"
    done < <(cd "$HOME" && find "$top" -type l -print 2>/dev/null)
  done
}

cmd_status() {
  local top k gnu=present
  [[ -d /gnu/store ]] || gnu=ABSENT
  echo "/gnu/store: $gnu    backups: $(ls -1d "$BASE"/*/ 2>/dev/null | wc -l) in $BASE"
  for top in "${PATHS[@]}"; do
    k=$(kind "$HOME/$top")
    case "$k" in
      store) printf 'STORE %s%s\n' "~/$top" "$([[ -e "$HOME/$top" ]] || echo '  (DANGLING)')" ;;
      dir)   local s; s=$(cd "$HOME" && find "$top" -type l -lname "$STORE_PREFIX*" | wc -l)
             printf '%-5s %s  (%s store links inside)\n' DIR "~/$top" "$s" ;;
      absent) ;;
      *)     printf '%-5s %s\n' "$(tr a-z A-Z <<<"$k")" "~/$top" ;;
    esac
  done
}

case "${1:-}" in
  backup)  cmd_backup ;;
  restore) shift; cmd_restore "$@" ;;
  retire)  cmd_retire ;;
  status)  cmd_status ;;
  *) sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac

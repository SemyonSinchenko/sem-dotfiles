# sysconfig (os/Containerfile): guix for login shells.
# ~/.config/guix/current — after the user's `guix pull`; otherwise the guix
# from the initial install.  The guix home profile sources its own ~/.profile.
if [ -x "$HOME/.config/guix/current/bin/guix" ]; then
  PATH="$HOME/.config/guix/current/bin:$PATH"
elif [ -x /var/guix/profiles/per-user/root/current-guix/bin/guix ]; then
  PATH="/var/guix/profiles/per-user/root/current-guix/bin:$PATH"
fi
export PATH
export GUIX_LOCPATH="${GUIX_LOCPATH:-$HOME/.guix-home/profile/lib/locale}"

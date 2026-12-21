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
# No offloading: there are no build machines, and the offload hook (run by
# the daemon as User=guix-daemon) dies on getpw(): on Silverblue that
# sysusers account is in /usr/lib/passwd (nss-altfiles), which Guix's glibc
# does not read.  The client decides per session (it overrides
# guix-daemon --no-offload), so the option goes to every guix command here.
case " ${GUIX_BUILD_OPTIONS:-} " in
  *" --no-offload "*) ;;
  *) export GUIX_BUILD_OPTIONS="${GUIX_BUILD_OPTIONS:+$GUIX_BUILD_OPTIONS }--no-offload" ;;
esac

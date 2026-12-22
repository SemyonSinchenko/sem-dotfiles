;;; home/gnome.scm — GNOME Shell extensions.
;;;
;;; The extensions are packages built from extensions.gnome.org zips for
;;; the host's GNOME Shell (sem/packages/gnome-extensions.scm).  They go
;;; into the Home profile: ~/.guix-home/profile/share is on the session's
;;; XDG_DATA_DIRS, so the shell finds them as system extensions under
;;; share/gnome-shell/extensions/<uuid>.  Not in
;;; ~/.local/share/gnome-shell/extensions: with
;;; allow-extension-installation=false (dconf/org-gnome-shell.ini, which
;;; keeps extensions.gnome.org from replacing them) GNOME Shell 51 skips
;;; the user directory altogether (ui/extensionSystem.js).
;;; dconf/org-gnome-shell.ini enables them (enabled-extensions) and holds
;;; their settings.  The shell reads new extensions at the next login.

(define-module (home gnome)
  #:use-module (gnu home services)
  #:use-module (sem packages gnome-extensions)
  #:export (%gnome-services))

(define %extensions
  (list gnome-shell-extension-appindicator-ego
        gnome-shell-extension-caffeine-ego
        gnome-shell-extension-focus-timer-ego
        gnome-shell-extension-gsconnect-ego
        gnome-shell-extension-just-perfection-ego))

(define %gnome-services
  (list
   (simple-service 'gnome-shell-extensions home-profile-service-type
                   %extensions)))

;;; home/gnome.scm — GNOME Shell extensions.
;;;
;;; The extensions are packages built from extensions.gnome.org zips for
;;; the host's GNOME Shell (sem/packages/gnome-extensions.scm).  Each one is
;;; linked into ~/.local/share/gnome-shell/extensions/<uuid>, where the
;;; shell looks for user extensions; dconf/org-gnome-shell.ini enables them
;;; (enabled-extensions) and holds their settings.  The shell reads new
;;; extensions at the next login.

(define-module (home gnome)
  #:use-module (gnu home services)
  #:use-module (guix gexp)
  #:use-module (sem packages gnome-extensions)
  #:export (%gnome-services))

(define %extensions
  (list gnome-shell-extension-appindicator-ego
        gnome-shell-extension-caffeine-ego
        gnome-shell-extension-focus-timer-ego
        gnome-shell-extension-gsconnect-ego
        gnome-shell-extension-just-perfection-ego))

(define (extension-link package)
  (let ((uuid (gnome-extension-uuid package)))
    (list (string-append ".local/share/gnome-shell/extensions/" uuid)
          (file-append package "/share/gnome-shell/extensions/" uuid))))

(define %gnome-services
  (list
   (simple-service 'gnome-shell-extensions home-files-service-type
                   (map extension-link %extensions))))

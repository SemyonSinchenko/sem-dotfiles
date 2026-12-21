;;; home/fonts.scm — fonts from Guix, for every kind of application.
;;;
;;; ~/.local/share/fonts is read by everyone: GNOME and host programs
;;; (host fontconfig), Guix programs (Guix fontconfig, <dir prefix="xdg">)
;;; and Flatpak apps (mounted as /run/host/user-fonts).  The fonts below go
;;; there as one directory, ~/.local/share/fonts/guix -> a store union;
;;; Flatpak apps can follow it because the global override exposes
;;; /gnu/store read-only (flatpak/overrides/global).  Other files in
;;; ~/.local/share/fonts are left alone.
;;;
;;; The OS image keeps its own fonts (GDM and GNOME Shell need them before
;;; login); the families below cover the same set for Guix programs, which
;;; do not read /usr/share/fonts.

(define-module (home fonts)
  #:use-module (gnu home services)
  #:use-module (gnu home services fontutils)
  #:use-module (gnu packages fonts)
  #:use-module (gnu packages ghostscript)
  #:use-module (guix gexp)
  #:use-module (guix packages)
  #:export (%font-services))

(define %fonts
  (list
   ;; GNOME UI and its defaults (same as the OS image)
   font-adwaita font-abattis-cantarell
   ;; Noto: most scripts, CJK, colour emoji, symbols (Symbola replacement)
   font-google-noto font-google-noto-sans-cjk font-google-noto-emoji
   ;; metric-compatible and classic families documents expect
   font-dejavu font-liberation font-ghostscript
   ;; terminal and editor (ghostty: font-family = JetBrains Mono)
   font-jetbrains-mono))

(define %font-directory
  ;; One directory with share/fonts of every package above.
  (file-union "sem-fonts"
              (map (lambda (pkg)
                     (list (package-name pkg) (file-append pkg "/share/fonts")))
                   %fonts)))

(define %font-services
  (list
   (simple-service 'fonts home-files-service-type
                   `((".local/share/fonts/guix" ,%font-directory)))
   ;; Generic families as in GNOME (its defaults are Adwaita Sans and
   ;; Adwaita Mono), so Qt and other non-GNOME programs look the same.
   ;; ~/.config/fontconfig/fonts.conf is read by host and Guix fontconfig.
   (simple-service 'font-defaults home-fontconfig-service-type
                   '((alias (family "sans-serif") (prefer (family "Adwaita Sans")))
                     (alias (family "monospace") (prefer (family "Adwaita Mono")))
                     (alias (family "emoji") (prefer (family "Noto Color Emoji")))))))

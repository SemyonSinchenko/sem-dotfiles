;;; sem/packages/gnome-extensions.scm — GNOME Shell extensions from
;;; extensions.gnome.org (EGO).
;;;
;;; The shell is the host's (Fedora), not Guix's, so the extensions come as
;;; the EGO builds for its version: extension-info?uuid=<uuid>&shell_version=<N>
;;; gives the version number; the zip below is that version.  The package
;;; holds share/gnome-shell/extensions/<uuid> with compiled schemas;
;;; home/gnome.scm puts it into the Home profile (a system data dir) and
;;; dconf/org-gnome-shell.ini enables it.
;;;
;;; Update for a new GNOME release: for each uuid,
;;;   curl 'https://extensions.gnome.org/extension-info/?uuid=<uuid>&shell_version=<N>'
;;; then set the version here and the hash from `guix download <url>'.

(define-module (sem packages gnome-extensions)
  #:use-module (guix packages)
  #:use-module (guix download)
  #:use-module (guix gexp)
  #:use-module (guix utils)
  #:use-module (guix build-system copy)
  #:use-module ((guix licenses) #:prefix license:)
  #:use-module (gnu packages compression)
  #:use-module (gnu packages glib)
  #:export (gnome-extension-uuid))

(define (ego-url uuid version)
  ;; EGO serves version zips under the uuid without "@".
  (string-append "https://extensions.gnome.org/extension-data/"
                 (string-delete #\@ uuid) ".v" (number->string version)
                 ".shell-extension.zip"))

(define* (ego-extension name uuid ego-version hash
                        #:key synopsis home-page license)
  (package
    (name (string-append "gnome-shell-extension-" name "-ego"))
    ;; Inside `package', `version' is the field value (a string).
    (version (number->string ego-version))
    (source
     (origin
       (method url-fetch)
       (uri (ego-url uuid ego-version))
       (sha256 (base32 hash))))
    (build-system copy-build-system)
    (arguments
     (list
      #:install-plan
      #~'(("." #$(string-append "share/gnome-shell/extensions/" uuid "/")))
      #:phases
      #~(modify-phases %standard-phases
          ;; The zip has no top directory; the standard unpack would enter
          ;; its first subdirectory.
          (replace 'unpack
            (lambda* (#:key source #:allow-other-keys)
              (mkdir "extension")
              (chdir "extension")
              (invoke "unzip" "-q" source)))
          ;; EGO zips ship schema sources only; GNOME Shell reads
          ;; schemas/gschemas.compiled of the extension.
          (add-after 'install 'compile-schemas
            (lambda _
              (let ((dir (string-append #$output "/share/gnome-shell/extensions/"
                                        #$uuid "/schemas")))
                (when (file-exists? dir)
                  (invoke "glib-compile-schemas" dir))))))))
    (native-inputs (list unzip (list glib "bin")))
    (properties `((gnome-extension-uuid . ,uuid)))
    (home-page home-page)
    (synopsis synopsis)
    ;; "@" starts Texinfo markup in descriptions.
    (description (string-append synopsis " (GNOME Shell extension "
                                (string-join (string-split uuid #\@) "@@")
                                ", version " (number->string ego-version)
                                " from extensions.gnome.org)."))
    (license license)))

(define (gnome-extension-uuid package)
  "The extension uuid of PACKAGE, a package from this module."
  (assoc-ref (package-properties package) 'gnome-extension-uuid))

;;; Versions for GNOME Shell 51 (Fedora 45).

(define-public gnome-shell-extension-appindicator-ego
  (ego-extension "appindicator" "appindicatorsupport@rgcjonas.gmail.com" 66
                 "1pk08rf4m20czjxl631192gaj83hrbnv0ayfw3z89wc45grhxzll"
                 #:synopsis "AppIndicator and KStatusNotifierItem support"
                 #:home-page "https://github.com/ubuntu/gnome-shell-extension-appindicator"
                 #:license license:gpl2+))

(define-public gnome-shell-extension-caffeine-ego
  (ego-extension "caffeine" "caffeine@patapon.info" 61
                 "0r51wr0gjk89nml8f036z89f3x1fns2b0a2iqjjnphk239nrri9y"
                 #:synopsis "Disable the screensaver and auto suspend"
                 #:home-page "https://github.com/eonpatapon/gnome-shell-extension-caffeine"
                 #:license license:gpl2+))

(define-public gnome-shell-extension-focus-timer-ego
  (ego-extension "focus-timer" "focus-timer@focustimerhq.github.io" 6
                 "1ccswg1zrz6ha0dzq9dgs35z7l1nzdn7iygvbz7i9j6z6ihm8pip"
                 #:synopsis "Panel indicator for the Focus Timer application"
                 #:home-page "https://github.com/focustimerhq/FocusTimer"
                 #:license license:gpl3+))

(define-public gnome-shell-extension-gsconnect-ego
  (let ((base (ego-extension
               "gsconnect" "gsconnect@andyholmes.github.io" 74
               "13962adsq6bfi6kh48n39zy8v24mzagpa0kjfwz1k8x29y6kqa9h"
               #:synopsis "KDE Connect implementation for GNOME"
               #:home-page "https://github.com/GSConnect/gnome-shell-extension-gsconnect"
               #:license license:gpl2+)))
    (package
      (inherit base)
      (arguments
       (substitute-keyword-arguments (package-arguments base)
         ((#:phases phases)
          #~(modify-phases #$phases
              ;; GSConnect takes its schemas and translations from the
              ;; extension directory only when that directory is under
              ;; ~/.local/share/gnome-shell (utils/setup.js); otherwise it
              ;; uses the /usr/local paths of config.js and fails to start.
              ;; Point config.js at the extension directory in the store.
              (add-after 'install 'patch-config
                (lambda _
                  (let ((dir (string-append
                              #$output "/share/gnome-shell/extensions/"
                              "gsconnect@andyholmes.github.io")))
                    (substitute* (string-append dir "/config.js")
                      (("/usr/local/share/glib-2.0/schemas")
                       (string-append dir "/schemas"))
                      (("/usr/local/share/locale")
                       (string-append dir "/locale")))))))))))))

(define-public gnome-shell-extension-just-perfection-ego
  (ego-extension "just-perfection" "just-perfection-desktop@just-perfection" 38
                 "1hwlhbxmcrcc3dh7pcq363hydi7jx7mvv7ddmdx2sr8brhc168pd"
                 #:synopsis "Tweak and hide parts of the GNOME Shell interface"
                 #:home-page "https://gitlab.gnome.org/jrahmatzadeh/just-perfection"
                 #:license license:gpl3))

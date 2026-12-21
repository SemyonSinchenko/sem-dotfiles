;;; sem/packages/desktop.scm — glue for desktop applications from Guix.

(define-module (sem packages desktop)
  #:use-module (guix packages)
  #:use-module (guix gexp)
  #:use-module (guix download)
  #:use-module (guix git-download)
  #:use-module (guix build-system copy)
  #:use-module ((guix licenses) #:prefix license:)
  #:use-module (gnu packages bash)
  #:use-module (gnu packages compression)
  #:use-module (gnu packages kde-graphics)
  #:use-module (gnu packages kde-plasma)
  #:use-module (gnu packages pdf)
  #:use-module (gnu packages python)
  #:use-module (gnu packages freedesktop)
  #:use-module (guix utils)
  #:use-module (guix build-system trivial)
  #:use-module (gnu packages password-utils)
  #:use-module (gnu packages image)
  #:use-module (gnu packages kde-frameworks)
  #:use-module (gnu packages qt)
  #:use-module (gnu packages sync))


(define-public keepassxc-native-host
  ;; The native messaging manifest that lets KeePassXC-Browser talk to
  ;; KeePassXC.  KeePassXC writes it itself into ~/.mozilla, with the path of
  ;; whatever binary is running; here it lives in the profile instead, where
  ;; LibreWolf from Guix looks for it ($ICECAT_SYSTEM_DIR, i.e.
  ;; ~/.guix-home/profile/lib/icecat; same layout as passff-host).  Fields
  ;; as in KeePassXC 2.8.0, src/browser/NativeMessageInstaller.cpp.
  (package
    (name "keepassxc-native-host")
    (version (package-version keepassxc))
    (source #f)
    (build-system trivial-build-system)
    (arguments
     (list
      #:modules '((guix build utils))
      #:builder
      #~(begin
          (use-modules (guix build utils))
          (let ((dir (string-append #$output "/lib/icecat/native-messaging-hosts")))
            (mkdir-p dir)
            (call-with-output-file
                (string-append dir "/org.keepassxc.keepassxc_browser.json")
              (lambda (port)
                (format port "{
  \"name\": \"org.keepassxc.keepassxc_browser\",
  \"description\": \"KeePassXC integration with native messaging support\",
  \"path\": \"~a/bin/keepassxc-proxy\",
  \"type\": \"stdio\",
  \"allowed_extensions\": [\"keepassxc-browser@keepassxc.org\"]
}~%"
                        #$(this-package-input "keepassxc"))))))))
    (inputs (list keepassxc))
    (home-page (package-home-page keepassxc))
    (synopsis "KeePassXC native messaging manifest for LibreWolf and IceCat")
    (description "The manifest that connects the KeePassXC-Browser extension
to @command{keepassxc-proxy}, installed where LibreWolf and IceCat from Guix
look for native messaging hosts.")
    (license (package-license keepassxc))))

(define-public nextcloud-client/latest
  ;; Guix has 3.17.5; the client upstream is at 35.x (the version numbers
  ;; follow the server since 2025).  The Guix recipe with a newer source;
  ;; the unit tests are off (a part of them crashes in the Guix build too,
  ;; see its #:test-exclude).
  (package
    (inherit nextcloud-client)
    (version "35.0.6")
    (source
     (origin
       (inherit (package-source nextcloud-client))
       (uri (git-reference
             (url "https://github.com/nextcloud/desktop")
             (commit (string-append "v" version))))
       (file-name (git-file-name "nextcloud-client" version))
       (sha256 (base32 "0l2c2s7kdrk2r7qakwd9ransrjiilyqxj9hhw3j3pdkmx33p8ibr"))
       (patches '())))
    (arguments
     ;; gulie:suppress unused-variable
     (substitute-keyword-arguments (package-arguments nextcloud-client)
       ((#:tests? _ #t) #f)
       ((#:configure-flags flags)
        #~(cons "-DBUILD_TESTING=OFF" (delete "-DUNIT_TESTING=ON" #$flags)))))
    (inputs (modify-inputs (package-inputs nextcloud-client)
              (append kdsingleapplication)))))

(define %qt-color-widgets-for-flameshot
  ;; The commit Flameshot 15.0.0 pins with FetchContent (CMakeLists.txt);
  ;; it is used from external/ instead of being downloaded.
  (let ((commit "5d52e907e50dc88cf969b41cea44665ff6c475b1"))
    (origin
      (method git-fetch)
      (uri (git-reference
            (url "https://gitlab.com/mattbas/Qt-Color-Widgets.git")
            (commit commit)))
      (file-name (git-file-name "qt-color-widgets" (string-take commit 7)))
      (sha256 (base32 "11nhypb1d28jyhdn04n5s4vl18g28my8xqzqpz0bvgv3bhzwg3c1")))))

(define-public flameshot/latest
  ;; Guix has 13.3.0.  15.0.0 with the Wayland clipboard (KF6GuiAddons),
  ;; as GNOME runs on Wayland here.
  (package
    (inherit flameshot)
    (version "15.0.0")
    (source
     (origin
       (method git-fetch)
       (uri (git-reference
             (url "https://github.com/flameshot-org/flameshot")
             (commit (string-append "v" version))))
       (file-name (git-file-name "flameshot" version))
       (sha256 (base32 "1cqr1ccxnrglcy96z1ls8vi5ckijwf8n0ys5bwijyhdp8pq8d1p6"))))
    (arguments
     ;; gulie:suppress unused-variable
     (substitute-keyword-arguments (package-arguments flameshot)
       ((#:configure-flags flags)
        #~(cons "-DUSE_WAYLAND_CLIPBOARD=ON" #$flags))
       ((#:phases phases #~%standard-phases)
        #~(modify-phases #$phases
            (add-after 'unpack 'add-qt-color-widgets
              (lambda _
                (copy-recursively #$%qt-color-widgets-for-flameshot
                                  "external/Qt-Color-Widgets")))))))
    (inputs (modify-inputs (package-inputs flameshot)
              (delete "qtcolorwidgets")
              (append kguiaddons)))
    (description "Flameshot is a screenshot program with an in-app editor
(arrows, text, blur) and a D-Bus interface.")))

;; Krita 6 is the Qt 6 build of the same code base as Krita 5.3
;; (BUILD_WITH_QT6); Guix packages Krita 5.2 on Qt 5.  The inputs are
;; the Qt 6 / KDE Frameworks 6 counterparts of Guix's; KSeExpr has no
;; Qt 6 package in Guix, so the SeExpr fill layer is left out.
;; xsimd 13 from Guix is accepted (Krita looks for 14, then older).
(define-public krita/6
  (package
    (inherit krita)
    (version "6.0.5.1")
    (source
     (origin
       (method url-fetch)
       (uri (string-append "mirror://kde/stable/krita/6.0.5/krita-"
                           version ".tar.xz"))
       (sha256
        (base32 "0zggwcp3m1gpsgvnb0gpmwzax650mdvmiavvvqhjhyvpjvbssl8v"))))
    (arguments
     ;; Guix's Krita leaves #:qtbase at its Qt 5 default.
     (cons* #:qtbase qtbase
            (substitute-keyword-arguments (package-arguments krita)
              ;; Upstream refuses a Qt 6 build against an unpatched Qt
              ;; unless asked (its own releases bundle a patched Qt); this
              ;; package is for this machine, not for distribution.
              ((#:configure-flags flags)
               `(cons* "-DBUILD_WITH_QT6=ON" "-DALLOW_UNSTABLE=QT6" ,flags)))))
    (native-inputs
     (modify-inputs (package-native-inputs krita)
       (delete "qwt")
       (replace "kitemmodels" kitemmodels)
       ;; Python plugins (krita-ai-diffusion) need SIP and PyQt 6 at build
       ;; time; Guix's Krita gets Python only through PyQt 5.
       (append python-pyqt-builder python-sip wayland)))
    (inputs
     (modify-inputs (package-inputs krita)
       (delete "kseexpr" "qtx11extras" "python-pyqt5-sip" "poppler-qt5")
       (replace "karchive" karchive)
       (replace "kcompletion" kcompletion)
       (replace "kconfig" kconfig)
       (replace "kcoreaddons" kcoreaddons)
       (replace "kcrash" kcrash)
       (replace "kguiaddons" kguiaddons)
       (replace "ki18n" ki18n)
       (replace "kiconthemes" kiconthemes)
       (replace "kio" kio)
       (replace "kitemviews" kitemviews)
       (replace "kwidgetsaddons" kwidgetsaddons)
       (replace "kwindowsystem" kwindowsystem)
       (replace "kxmlgui" kxmlgui)
       (replace "libkdcraw-qt5" libkdcraw)
       (replace "python-pyqt" python-pyqt-6)
       (replace "qtbase" qtbase)
       (replace "qtdeclarative" qtdeclarative)
       (replace "qtmultimedia" qtmultimedia)
       (replace "qtsvg" qtsvg)
       (replace "qtwayland" qtwayland)
       (replace "quazip-qt5" quazip)
       (append kcolorscheme poppler-qt6 python qt5compat wayland
               wayland-protocols)))))

(define-public krita-ai-diffusion
  ;; The Krita plugin (pykrita); the 2.x line needs Krita 6 (krita/6
  ;; above).  The plugin keeps its settings, logs and the local ComfyUI
  ;; server in ~/.local/share/krita/ai_diffusion, so its own directory
  ;; may be read-only (home/desktop.scm links it from the store).
  (package
    (name "krita-ai-diffusion")
    (version "2.0.1")
    (source
     (origin
       (method url-fetch)
       (uri (string-append "https://github.com/Acly/krita-ai-diffusion"
                           "/releases/download/v" version
                           "/krita_ai_diffusion-" version ".zip"))
       (sha256 (base32 "1mvwbi3spm2czzk32xsjj4cvm57kjch8fhykp6xwgciw5d7y4ijv"))))
    (build-system copy-build-system)
    (arguments
     (list
      #:install-plan #~'(("ai_diffusion" "share/krita/pykrita/ai_diffusion")
                         ("ai_diffusion.desktop" "share/krita/pykrita/"))
      #:phases
      #~(modify-phases %standard-phases
          ;; The zip has two top-level entries; unpack into a directory.
          (replace 'unpack
            (lambda* (#:key source #:allow-other-keys)
              (mkdir "plugin")
              (chdir "plugin")
              (invoke "unzip" "-q" source))))))
    (native-inputs (list unzip))
    (home-page "https://github.com/Acly/krita-ai-diffusion")
    (synopsis "Generative AI (Stable Diffusion, ComfyUI) plugin for Krita")
    (description "A Krita plugin for image generation, inpainting and
upscaling with diffusion models.  It runs a local ComfyUI server that it
installs itself, or connects to a remote one.")
    (license license:gpl3+)))

(define-public digikam/breeze
  ;; digiKam with the Breeze widget style, colour schemes and icons.  Its
  ;; default style is "Breeze" (core/libs/settings/applicationsettings.cpp)
  ;; and it ships no icons of its own, but the Guix wrapper only carries
  ;; KDE Frameworks plugins, so outside Plasma it silently falls back to
  ;; Fusion with whatever icons the session has.  This package mirrors
  ;; digiKam and puts Breeze in front of the two programs; the rest of the
  ;; session is not touched.  digiKam's own colour themes (Settings >
  ;; Themes) are in its share/digikam/colorschemes.
  (package
    (name "digikam")
    (version (package-version digikam))
    (source #f)
    (build-system trivial-build-system)
    (arguments
     (list
      #:modules '((guix build utils))
      #:builder
      #~(begin
          (use-modules (guix build utils))
          (let ((orig #$digikam)
                (out #$output))
            (define (entries dir)
              ;; Names in DIR, without dot files.
              (let ((d (opendir dir)))
                (let loop ((acc '()))
                  (let ((e (readdir d)))
                    (if (eof-object? e)
                        (begin (closedir d) (reverse acc))
                        (loop (if (string-prefix? "." e) acc (cons e acc))))))))
            (define (link-all from to except)
              (mkdir-p to)
              (for-each (lambda (e)
                          (unless (member e except)
                            (symlink (string-append from "/" e)
                                     (string-append to "/" e))))
                        (entries from)))
            (link-all orig out '("bin" "share"))
            (link-all (string-append orig "/share") (string-append out "/share")
                      '("applications"))
            ;; Launchers name the program by store path: point them here.
            (mkdir-p (string-append out "/share/applications"))
            (for-each (lambda (e)
                        (let ((dest (string-append out "/share/applications/" e)))
                          (copy-file (string-append orig "/share/applications/" e) dest)
                          (substitute* dest ((orig) out))))
                      (entries (string-append orig "/share/applications")))
            (link-all (string-append orig "/bin") (string-append out "/bin")
                      '("digikam" "showfoto"))
            (for-each
             (lambda (program)
               (let ((file (string-append out "/bin/" program)))
                 (call-with-output-file file
                   (lambda (port)
                     (format port "#!~a/bin/bash
export QT_PLUGIN_PATH=\"~a/lib/qt6/plugins${QT_PLUGIN_PATH:+:}$QT_PLUGIN_PATH\"
export XDG_DATA_DIRS=\"${XDG_DATA_DIRS:-/usr/local/share:/usr/share}:~a/share:~a/share\"
exec ~a/bin/~a \"$@\"~%"
                             #$bash-minimal #$breeze #$breeze-icons #$breeze
                             orig program)))
                 (chmod file #o555)))
             '("digikam" "showfoto"))))))
    (inputs (list bash-minimal breeze breeze-icons digikam))
    (home-page (package-home-page digikam))
    (synopsis "Photo manager, with the Breeze style and icons")
    (description
     "This package runs digiKam and Showfoto with the Breeze widget style,
colour schemes and icon theme available, as on the KDE Plasma desktop.")
    (license (package-license digikam))))

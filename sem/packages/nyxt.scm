;;; sem/packages/nyxt.scm — Nyxt, the Common Lisp web browser, built from a
;;; pinned commit with SBCL and the WebKitGTK renderer.
;;;
;;; Guix removed its nyxt package (3.11.7) in January 2026.  Nyxt 5 builds
;;; with ocicl, which downloads the Lisp dependencies; here they come from
;;; the release tarball nyxt-<release>-ocicl.tar.gz instead (one origin, no
;;; network in the build), and aux-files/nyxt/build.lisp resolves systems
;;; the way ocicl does.
;;;
;;; Update: pick a commit, set %nyxt-commit and the source hash; if its
;;; ocicl.csv differs from the release the deps tarball belongs to, point
;;; %nyxt-deps-release at a release with the same ocicl.csv.  build.lisp
;;; stops with "ocicl.csv pins X, but ... is not in the dependency tarball"
;;; when they do not match.
;;;
;;; Renderer: upstream's default is CEF (a Chromium binary distribution,
;;; not in Guix); WebKitGTK ("gtk") is the supported alternative.

(define-module (sem packages nyxt)
  #:use-module (guix packages)
  #:use-module (guix download)
  #:use-module (guix git-download)
  #:use-module (guix gexp)
  #:use-module (guix build-system gnu)
  #:use-module ((guix licenses) #:prefix license:)
  #:use-module (gnu packages bash)
  #:use-module (gnu packages c)
  #:use-module (gnu packages enchant)
  #:use-module (gnu packages freedesktop)
  #:use-module (gnu packages glib)
  #:use-module (gnu packages gnome)
  #:use-module (gnu packages gstreamer)
  #:use-module (gnu packages gtk)
  #:use-module (gnu packages libffi)
  #:use-module (gnu packages lisp)
  #:use-module (gnu packages pkg-config)
  #:use-module (gnu packages sqlite)
  #:use-module (gnu packages tls)
  #:use-module (gnu packages webkit)
  #:use-module (gnu packages xorg))

(define %nyxt-commit "0fb5712014671173763bbe8fc874e59d19175783")

(define %nyxt-deps-release "5.3.0")

(define %nyxt-deps
  (origin
    (method url-fetch)
    (uri (string-append "https://github.com/atlas-engineer/nyxt/releases/download/"
                        %nyxt-deps-release "/nyxt-" %nyxt-deps-release "-ocicl.tar.gz"))
    (sha256 (base32 "105dgqv45aspmzwpazzr9kzqgr822qzy4n5agxa4bl055g74drir"))))

(define %build.lisp
  (local-file (string-append (dirname (search-path %load-path "sem/packages/nyxt.scm"))
                             "/aux-files/nyxt/build.lisp")
              "nyxt-build.lisp"))

(define-public nyxt
  (package
    (name "nyxt")
    (version (git-version "5.3.0" "0" %nyxt-commit))
    (source
     (origin
       (method git-fetch)
       (uri (git-reference
             (url "https://github.com/atlas-engineer/nyxt")
             (commit %nyxt-commit)))
       (file-name (git-file-name name version))
       (sha256 (base32 "0s6zlyy4nyrxj81ly7ckq9xgsi1wk57c75k3pxcbi6iw2ccbp53c"))))
    (build-system gnu-build-system)
    (arguments
     (list
      #:tests? #f                       ; the test suite needs a display and network
      #:strip-binaries? #f              ; stripping breaks SBCL images
      #:phases
      #~(modify-phases %standard-phases
          (delete 'configure)
          (add-after 'unpack 'unpack-deps
            (lambda _
              (mkdir "deps")
              (invoke "tar" "xzf" #$%nyxt-deps "-C" "deps")))
          (add-before 'build 'build-cl-clipboard
            ;; cl-clipboard compiles its C helper with make on first load;
            ;; build it here so the path is known for the wrapper.
            (lambda _
              (let ((dir (car (find-files "deps/ocicl" "^cl-clipboard-"
                                          #:directories? #t))))
                (invoke "make" "-C" dir "CC=gcc"))))
          (replace 'build
            (lambda* (#:key inputs #:allow-other-keys)
              (setenv "HOME" (getcwd))
              (setenv "NYXT_SRC" (getcwd))
              (setenv "NYXT_DEPS" (string-append (getcwd) "/deps/ocicl"))
              (setenv "NASDF_USE_LOGICAL_PATHS" "true")
              (setenv "NYXT_RENDERER" "gtk")
              ;; CFFI opens the libraries by name while building.
              (setenv "LD_LIBRARY_PATH" (getenv "LIBRARY_PATH"))
              (invoke "sbcl" "--dynamic-space-size" "8192" "--no-userinit"
                      "--non-interactive" "--load" #$%build.lisp)))
          (replace 'install
            ;; bin/nyxt is the SBCL image.  share/nyxt holds the sources:
            ;; Nyxt finds them relative to the binary for describe-*,
            ;; source links and the NYXT: logical host.
            (lambda _
              (let ((share (string-append #$output "/share")))
                (install-file "nyxt" (string-append #$output "/bin"))
                (install-file (car (find-files "deps/ocicl" "^libcl-clipboard\\.so$"))
                              (string-append #$output "/lib"))
                (copy-recursively "source" (string-append share "/nyxt/source"))
                (copy-recursively "libraries" (string-append share "/nyxt/libraries"))
                (for-each (lambda (f) (install-file f (string-append share "/nyxt")))
                          '("nyxt.asd" "ocicl.csv"))
                (install-file "assets/nyxt.desktop" (string-append share "/applications"))
                (for-each
                 (lambda (size)
                   (let ((dir (string-append share "/icons/hicolor/"
                                             size "x" size "/apps")))
                     (mkdir-p dir)
                     (copy-file (string-append "assets/icons/nyxt_" size "x" size ".png")
                                (string-append dir "/nyxt.png"))))
                 '("16" "32" "128" "256" "512")))))
          (add-after 'install 'wrap
            (lambda* (#:key inputs #:allow-other-keys)
              (let ((libs (map (lambda (name)
                                 (string-append (assoc-ref inputs name) "/lib"))
                               '("glib" "gtk+" "webkitgtk-for-gtk3"
                                 "gobject-introspection"
                                 "cairo" "pango" "gdk-pixbuf" "libffi" "sqlite"
                                 "openssl" "libfixposix" "enchant" "wayland" "libx11"))))
                (wrap-program (string-append #$output "/bin/nyxt")
                  `("CL_CLIPBOARD_LIBRARY" =
                    (,(string-append #$output "/lib/libcl-clipboard.so")))
                  `("LD_LIBRARY_PATH" ":" prefix ,libs)
                  `("GIO_EXTRA_MODULES" ":" prefix
                    (,(string-append (assoc-ref inputs "glib-networking")
                                     "/lib/gio/modules")))
                  `("GI_TYPELIB_PATH" ":" prefix (,(getenv "GI_TYPELIB_PATH")))
                  `("GST_PLUGIN_SYSTEM_PATH" ":" prefix
                    (,(getenv "GST_PLUGIN_SYSTEM_PATH")))
                  `("XDG_DATA_DIRS" ":" prefix
                    (,(string-append (assoc-ref inputs "gsettings-desktop-schemas")
                                     "/share"))))))))))
    ;; gobject-introspection: also at run time (libgirepository through
    ;; LD_LIBRARY_PATH and GI_TYPELIB_PATH in the wrapper).
    (native-inputs (list gobject-introspection pkg-config sbcl))
    (inputs
     (list bash-minimal
           cairo
           enchant
           gdk-pixbuf
           glib
           glib-networking
           gsettings-desktop-schemas
           gst-libav
           gst-plugins-bad
           gst-plugins-base
           gst-plugins-good
           gtk+
           libffi
           libfixposix
           libx11
           openssl
           pango
           sqlite
           wayland
           webkitgtk-for-gtk3))
    (home-page "https://nyxt-browser.com/")
    (synopsis "Keyboard-driven web browser extensible in Common Lisp")
    (description "Nyxt is a web browser with Emacs and vi key bindings that is
configured and extended in Common Lisp while it runs.  This build uses the
WebKitGTK renderer and SBCL.")
    (license license:bsd-3)))

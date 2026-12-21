;;; sem/packages/toolchains.scm — prebuilt toolchains as store packages.
;;;
;;; Rust   — official distributions from static.rust-lang.org (like
;;;          rust-overlay); the hash is exactly the sha256 published next
;;;          to the tarball (`<url>.sha256`), so checking = matching upstream.
;;; Python — python-build-standalone (astral-sh), hash from the release's
;;;          SHA256SUMS.
;;;
;;; Both are FHS binaries: patchelf via (sem build binary), smoke test in the
;;; build chroot.  `guix refresh` does not update them (there is no updater
;;; for static.rust-lang.org; a PBS version = date tag + CPython version):
;;; a new version = a new `(define-public …)` line with the version and the
;;; hex hash from the upstream file.  No state of its own — just this file.

(define-module (sem packages toolchains)
  #:use-module (guix packages)
  #:use-module (guix download)
  #:use-module (guix gexp)
  #:use-module (guix base16)
  #:use-module (guix utils)
  #:use-module (guix build-system copy)
  #:use-module ((guix licenses) #:prefix license:)
  #:use-module (gnu packages base)
  #:use-module (gnu packages gcc)
  #:use-module (gnu packages elf)
  #:use-module (gnu packages compression)
  #:use-module (gnu packages bash)
  #:use-module (sem build binary)
  #:export (rust-toolchain python-standalone))

;;; ---------------------------------------------------------------- Rust

(define %rust-without
  ;; Docs (~600 MB unpacked) and JSON docs are not needed in a profile.
  "rust-docs,rust-docs-json-preview")

(define (rust-toolchain version sha256-hex)
  (package
    (name "rust-bin")
    (version version)
    (source
     (origin
       (method url-fetch)
       (uri (string-append "https://static.rust-lang.org/dist/rust-" version
                           "-x86_64-unknown-linux-gnu.tar.xz"))
       (sha256 (base16-string->bytevector sha256-hex))))
    (build-system copy-build-system)
    (arguments
     (list
      #:strip-binaries? #f
      #:modules '((guix build copy-build-system) (guix build utils) (guix elf)
                  (ice-9 popen) (ice-9 rdelim) (ice-9 binary-ports)
                  (srfi srfi-1) (srfi srfi-26))
      #:phases
      #~(modify-phases %standard-phases
          (replace 'install
            (lambda* (#:key outputs #:allow-other-keys)
              (invoke "bash" "./install.sh"
                      (string-append "--prefix=" (assoc-ref outputs "out"))
                      (string-append "--without=" #$%rust-without)
                      "--disable-ldconfig")))
          (add-after 'install 'patchelf
            #$(patchelf-phase (list glibc (list gcc "lib") zlib)))
          #$@(if (version>=? version "1.90")
                 ;; Since 1.90 rustc links with the bundled rust-lld,
                 ;; bypassing Guix's ld-wrapper: binaries get no RUNPATH to
                 ;; libgcc_s and do not run without FHS.  Restore linking
                 ;; via cc (ld-wrapper) for every entry point that links.
                 #~((add-after 'patchelf 'use-cc-linker
                      (lambda* (#:key outputs #:allow-other-keys)
                        (let ((bin (string-append (assoc-ref outputs "out")
                                                  "/bin")))
                          (for-each
                           (lambda (prog)
                             (let ((real (string-append bin "/." prog "-real"))
                                   (wrap (string-append bin "/" prog)))
                               (when (file-exists? wrap)
                                 (rename-file wrap real)
                                 (call-with-output-file wrap
                                   (lambda (p)
                                     (format p "#!~a/bin/sh~%exec ~a ~a \"$@\"~%"
                                             #$bash-minimal real
                                             "-C linker-features=-lld")))
                                 (chmod wrap #o555))))
                           '("rustc" "rustdoc" "clippy-driver"))))))
                 #~())
          (add-after 'validate-runpath 'smoke-test
            (lambda* (#:key outputs #:allow-other-keys)
              (let ((out (assoc-ref outputs "out")))
                (invoke (string-append out "/bin/rustc") "--version")
                (invoke (string-append out "/bin/cargo") "--version")))))))
    (native-inputs (list patchelf))
    (inputs (list glibc (list gcc "lib") zlib bash-minimal))
    (supported-systems '("x86_64-linux"))
    (home-page "https://rust-lang.org/")
    (synopsis "Rust toolchain from static.rust-lang.org")
    (description "The official binary distribution of Rust.  The linker is
`cc` from the profile: install `gcc-toolchain` alongside.")
    (license (list license:asl2.0 license:expat))))

(define-public rust-bin-1.96
  (rust-toolchain "1.96.0"
                  "c295047583a56238ea06b43f849f4b877fa12bfd4c7103f8d9a74c94c9c4e108"))

(define-public rust-bin-1.81
  (rust-toolchain "1.81.0"
                  "1a9ee8caaa18a3e433fef93cea8a55dc1ebd478ed761b2fef69d4565f9d00e7f"))

;;; -------------------------------------------------------------- Python

(define (python-standalone version tag sha256-hex)
  "CPython from python-build-standalone, install_only_stripped variant."
  (package
    (name "python-standalone")
    (version version)
    (source
     (origin
       (method url-fetch)
       (uri (string-append
             "https://github.com/astral-sh/python-build-standalone/releases/download/"
             tag "/cpython-" version "+" tag
             "-x86_64-unknown-linux-gnu-install_only_stripped.tar.gz"))
       (sha256 (base16-string->bytevector sha256-hex))))
    (build-system copy-build-system)
    (arguments
     (fhs-binary-arguments
      '(("." "."))
      ;; gcc:lib — 3.15 links against libgcc_s; plus what manylinux
      ;; considers "system" (libstdc++, libz).  glibc also applies the
      ;; python executable's DT_RPATH to extensions loaded via dlopen
      ;; (if they lack their own RUNPATH; auditwheel writes DT_RPATH) —
      ;; so numpy/pyarrow wheels work without FHS.
      (list glibc (list gcc "lib") zlib)
      #:force-rpath? #t
      ;; libpython3.so: DT_NEEDED = literal "$ORIGIN/../lib/libpython3.12.so.1.0",
      ;; validate-runpath does not understand this form (false error); the
      ;; smoke test below replaces the check.
      #:validate-runpath? #f
      #:smoke-test
      `(,(string-append "bin/python" (version-major+minor version))
        "-c" "import ssl, sqlite3, zlib, ctypes, lzma, bz2, readline; print('ok')")))
    (native-inputs (list patchelf))
    (inputs (list glibc (list gcc "lib") zlib))
    (native-search-paths '())   ;leave the profile's PYTHONPATH alone
    (supported-systems '("x86_64-linux"))
    (home-page "https://github.com/astral-sh/python-build-standalone")
    (synopsis "CPython from python-build-standalone")
    (description "The prebuilt CPython build used by uv.  uv finds it via
PATH (UV_PYTHON_PREFERENCE=only-system, UV_PYTHON_DOWNLOADS=never).")
    (license license:psfl)))

(define-public python-standalone-3.12
  (python-standalone "3.12.16" "20261211"
                     "cd332a11067f6b347839bc5f88a350b0bc00437a1e1db7629d66e03a7d4fba56"))

(define-public python-standalone-3.15
  (python-standalone "3.15.3" "20261211"
                     "9df18f1211e53504f276e17c4f5a4d833ab1a7d18dc33ca61d26cdfeb8d1ded1"))

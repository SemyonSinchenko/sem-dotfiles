;;; sem/build/binary.scm — helpers for packages built from prebuilt binaries.
;;;
;;; Not a build-system and not a wrapper around `package`: the procedures
;;; return values for ordinary fields (`arguments`, `inputs`), and the package
;;; is written with the standard `(package ...)` form.  That way
;;; `guix refresh -u` updates the version and hash directly in the package
;;; definition text (package-location points there, not here).
;;;
;;; Release shapes:
;;;   static   — a single static binary (musl/Go):
;;;              copy-build-system + a check that the ELF has no PT_INTERP;
;;;   fhs      — a dynamic binary built for FHS: copy-build-system + patchelf
;;;              (interpreter → ld-linux from Guix glibc, RUNPATH → store),
;;;              modelled on nonguix's binary-build-system, but without it;
;;;   npm/python/appimage/toolchains — see the sibling modules (sem build *).

(define-module (sem build binary)
  #:use-module (guix gexp)
  #:use-module (ice-9 match)
  #:use-module (srfi srfi-1)
  #:export (github-release-uri
            static-binary-arguments
            fhs-binary-arguments
            patchelf-phase
            %elf-modules
            appimage-arguments))

(define* (github-release-uri repo version asset #:key (tag "~a"))
  "URL of a GitHub release asset.  REPO is \"owner/name\"; ASSET and TAG are
format templates where ~a is VERSION.  The result matches one of the
patterns of `updated-github-url' in (guix import github), so
`guix refresh -u' works."
  (string-append "https://github.com/" repo "/releases/download/"
                 (format #f tag version) "/" (format #f asset version)))

(define %elf-modules
  ;; Build-side modules of patchelf-phase and the ELF checks.
  '((guix build utils) (guix elf) (ice-9 popen) (ice-9 rdelim) (rnrs bytevectors)
    (ice-9 binary-ports) (srfi srfi-1) (srfi srfi-26)))

(define (static-binary-arguments install-plan)
  "copy-build-system arguments for a static binary.  INSTALL-PLAN is as
for copy-build-system, e.g. '((\"rg\" \"bin/\")).  The `check-static'
phase fails if an installed ELF has an interpreter (meaning the binary is
not static and the fhs shape is needed)."
  (list
   #:install-plan `',install-plan
   #:strip-binaries? #f                 ;hash = the release binary
   #:modules `((guix build copy-build-system) ,@%elf-modules)
   #:phases
   #~(modify-phases %standard-phases
       (add-after 'install 'check-static
         (lambda* (#:key outputs #:allow-other-keys)
           (for-each
            (lambda (f)
              (when (elf-file? f)
                (let ((elf (parse-elf (call-with-input-file f get-bytevector-all))))
                  (when (any (lambda (s) (= (elf-segment-type s) PT_INTERP))
                             (elf-segments elf))
                    (error "not a static ELF (has PT_INTERP):" f)))))
            (find-files (assoc-ref outputs "out"))))))))

(define (lib-gexp lib)
  "LIB is a package, (package \"output\") or a ready directory
(file-append …, e.g. (file-append nss \"/lib/nss\")); return a gexp for
the directory."
  ;; gulie:suppress unused-variable
  (match lib
    ((? file-append?) #~#$lib)
    ((pkg output) #~(string-append #$(gexp-input pkg output) "/lib"))
    (pkg #~(string-append #$pkg "/lib"))))

(define* (patchelf-phase libs #:key (extra-rpath '()) (force-rpath? #f))
  "Phase gexp: give every ELF in the output the ld-linux interpreter from
glibc (the first library in LIBS must be glibc) and RUNPATH = the existing
$ORIGIN entries + $out/lib + EXTRA-RPATH (relative to $out) + lib/ of LIBS.
FORCE-RPATH? writes DT_RPATH instead of DT_RUNPATH: DT_RPATH also applies to
the library's own dependencies (manylinux wheels after auditwheel rely on
this — vendored .libs find each other only transitively)."
  #~(lambda* (#:key outputs #:allow-other-keys)
      (define out (assoc-ref outputs "out"))
      (define libdirs (list #$@(map lib-gexp libs)))
      (define ld (string-append (car libdirs) "/ld-linux-x86-64.so.2"))
      (define (patchelf-output . args)
        (let* ((p (apply open-pipe* OPEN_READ "patchelf" args))
               (s (read-line p)))
          (close-pipe p)
          (if (eof-object? s) "" s)))
      (define (interp? f)
        (let ((elf (parse-elf (call-with-input-file f get-bytevector-all))))
          (any (lambda (s) (= (elf-segment-type s) PT_INTERP))
               (elf-segments elf))))
      (define %glibc-libs
        ;; Guix's ld.so finds these itself (its default path is its own lib/).
        '("libc.so.6" "libm.so.6" "libdl.so.2" "librt.so.1"
          "libpthread.so.0" "libutil.so.1" "ld-linux-x86-64.so.2"))
      (define (needed f)
        (let* ((p (open-pipe* OPEN_READ "patchelf" "--print-needed" f))
               (l (let loop ((acc '()))
                    (let ((s (read-line p)))
                      (if (eof-object? s) (reverse acc) (loop (cons s acc)))))))
          (close-pipe p)
          l))
      (for-each
       (lambda (f)
         (when (and (elf-file? f) (not (symbolic-link? f)))
           (make-file-writable f)
           (let* ((old (filter (cut string-prefix? "$ORIGIN" <>)
                               (string-split (patchelf-output "--print-rpath" f)
                                             #\:)))
                  (new (append old
                               (list (string-append out "/lib"))
                               (map (cut string-append out "/" <>)
                                    '#$extra-rpath)
                               libdirs))
                  ;; Minimal edit: set RUNPATH only if libraries outside
                  ;; glibc are needed.  A single-file Bun binary (claude
                  ;; from claude-agent-sdk) breaks on any RUNPATH edit:
                  ;; its payload sits at the end of the ELF.
                  (rpath? (or #$force-rpath?
                              (any (lambda (n) (not (member n %glibc-libs)))
                                   (needed f)))))
             ;; One call, --no-sort: patchelf 0.18's header sorting breaks
             ;; binaries with a non-standard layout (duckdb, lld) —
             ;; SIGSEGV on startup.
             (when (or rpath? (interp? f))
               (apply invoke "patchelf" "--no-sort"
                      (append (if #$force-rpath? '("--force-rpath") '())
                              (if rpath?
                                  (list "--set-rpath" (string-join new ":"))
                                  '())
                              (if (interp? f) (list "--set-interpreter" ld) '())
                              (list f)))))))
       (find-files out (lambda (f st) (eq? 'regular (stat:type st)))))))

(define* (fhs-binary-arguments install-plan libs #:key (extra-rpath '())
                               (validate-runpath? #t)
                               (force-rpath? #f)
                               (smoke-test #f))
  "copy-build-system arguments for a dynamic binary built for FHS.  LIBS is
a list of packages (or (package \"output\")), glibc first; the same ones
must go into `inputs'.  validate-runpath checks that every DT_NEEDED is
found; SMOKE-TEST — '(\"bin/x\" \"--version\") — runs in the build
chroot, which has no FHS (it catches, e.g., ELF damage done by patchelf)."
  (list
   #:install-plan `',install-plan
   #:strip-binaries? #f
   #:validate-runpath? validate-runpath?
   #:modules `((guix build copy-build-system) ,@%elf-modules)
   #:phases
   #~(modify-phases %standard-phases
       (add-after 'install 'patchelf
         #$(patchelf-phase libs #:extra-rpath extra-rpath
                           #:force-rpath? force-rpath?))
       #$@(if smoke-test
              #~((add-after (quote patchelf) (quote smoke-test)
                   (lambda* (#:key outputs #:allow-other-keys)
                     ;; Runs in the build chroot: there is no FHS there,
                     ;; so the binary works only with store paths.
                     (apply invoke
                            (string-append (assoc-ref outputs "out") "/"
                                           (car '#$smoke-test))
                            (cdr '#$smoke-test)))))
              #~()))))

;;; ------------------------------------------------------------ AppImage

(define* (appimage-arguments name libs #:key (extra-rpath '())
                             (desktop-file #f) (icon #f)
                             (smoke-test #f))
  "copy-build-system arguments for an AppImage (type 2).  Unpacking is done
by unsquashfs at the offset where the ELF runtime ends: no foreign code runs
during the build and FUSE is not needed.  AppDir → $out/share/NAME, the ELFs
inside are relinked against LIBS (glibc first) and their own usr/lib
(EXTRA-RPATH, relative to AppDir), $out/bin/NAME → AppRun, the .desktop file
(Exec fixed) and the icon go to share/.  SMOKE-TEST is the arguments for
$out/bin/NAME."
  (define appdir (string-append "share/" name))
  (list
   #:strip-binaries? #f
   ;; CEF/Electron load some libraries via dlopen; the smoke test checks
   ;; them instead.
   #:validate-runpath? #f
   #:modules `((guix build copy-build-system) ,@%elf-modules)
   #:phases
   #~(modify-phases %standard-phases
       (replace 'unpack
         (lambda* (#:key source #:allow-other-keys)
           ;; End of ELF = e_shoff + e_shnum * e_shentsize (ELF64, LE).
           (let* ((bv (call-with-input-file source
                        (lambda (p) (get-bytevector-n p 64))))
                  (shoff (bytevector-u64-ref bv #x28 (endianness little)))
                  (shentsize (bytevector-u16-ref bv #x3a (endianness little)))
                  (shnum (bytevector-u16-ref bv #x3c (endianness little)))
                  (offset (+ shoff (* shnum shentsize))))
             (invoke "unsquashfs" "-q" "-no-xattrs" "-d" "appdir"
                     "-o" (number->string offset) source)
             (chdir "appdir"))))
       (replace 'install
         (lambda* (#:key outputs #:allow-other-keys)
           (let* ((out (assoc-ref outputs "out"))
                  (dir (string-append out "/" #$appdir))
                  (bin (string-append out "/bin")))
             (copy-recursively "." dir)
             (mkdir-p bin)
             ;; AppRun locates itself via $0, which is wrong through a
             ;; profile symlink, hence a wrapper with an explicit APPDIR
             ;; (AppRun honours it).
             (call-with-output-file (string-append bin "/" #$name)
               (lambda (p)
                 (format p "#!/bin/sh~%APPDIR=~a exec ~a/AppRun \"$@\"~%"
                         dir dir)))
             (chmod (string-append bin "/" #$name) #o555)
             #$@(if desktop-file
                    #~((let ((d (string-append out "/share/applications")))
                         (mkdir-p d)
                         (copy-file #$desktop-file
                                    (string-append d "/" #$name ".desktop"))
                         (substitute* (string-append d "/" #$name ".desktop")
                           (("^Exec=[^ ]+")
                            (string-append "Exec=" bin "/" #$name)))))
                    #~())
             #$@(if icon
                    #~((install-file
                        #$icon
                        (string-append out "/share/icons/hicolor/256x256/apps")))
                    #~()))))
       (add-after 'install 'patchelf
         #$(patchelf-phase libs
                           #:extra-rpath (map (lambda (p)
                                                (string-append appdir "/" p))
                                              extra-rpath)))
       #$@(if smoke-test
              #~((add-after 'patchelf 'smoke-test
                   (lambda* (#:key outputs #:allow-other-keys)
                     (apply invoke
                            (string-append (assoc-ref outputs "out")
                                           "/bin/" #$name)
                            '#$smoke-test))))
              #~()))))

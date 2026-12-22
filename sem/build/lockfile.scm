;;; sem/build/lockfile.scm — npm and Python applications from a lockfile.
;;;
;;; The only piece of home-grown infrastructure in the channel.
;;;
;;; Scheme (like importNpmLock in Nix, but without a single "output hash"):
;;; the lockfile is the ecosystem's standard file, and each of its entries
;;; becomes an ordinary Guix `origin' with the hash FROM the lockfile, i.e.
;;; the hash the registry published:
;;;
;;;   npm    package-lock.json v3:  resolved + integrity (sha512);
;;;   python pylock.toml (PEP 751, `uv export --format pylock.toml`):
;;;          wheels[].url + hashes.sha256;
;;;   jvm    jars.tsv: Maven has no lockfile format, so the classpath that
;;;          coursier resolves is written as "URL<TAB>sha256" lines, each
;;;          jar checked against Maven Central's .sha1 (the update.sh next
;;;          to it).
;;;
;;; The daemon downloads them with its builtin downloader (like any tarball
;;; in Guix), and the build runs without network.  This avoids a
;;; fixed-output derivation running `npm ci`/`pip download`: the Guix daemon
;;; gives FODs network only via /dev/net/tun (slirp4netns), which the
;;; sandbox lacks, and "one hash for the whole tree" is harder to verify.
;;;
;;; No state outside git: the lockfile lives in sem/packages/lock/<name>/.
;;; Updating: regenerate the lockfile (the command is in lock/README.md),
;;; rebuild; the hashes are already inside the lockfile.

(define-module (sem build lockfile)
  #:use-module (guix gexp)
  #:use-module (guix packages)
  #:use-module (guix download)
  #:use-module (guix base64)
  #:use-module (guix base16)
  #:use-module ((guix build toml) #:select (parse-toml))
  #:use-module (ice-9 textual-ports)
  #:use-module (json)
  #:use-module (ice-9 match)
  #:use-module (ice-9 regex)
  #:use-module ((web uri) #:select (uri-decode))
  #:use-module (srfi srfi-1)
  #:use-module (gnu packages base)
  #:use-module (gnu packages bash)
  #:use-module (gnu packages compression)
  #:use-module (gnu packages node)
  #:use-module (gnu packages elf)
  #:use-module (sem build binary)
  #:export (npm-lock-sources
            npm-app-builder
            pylock-wheels
            python-app-builder
            jar-lock-sources
            jvm-app-builder))

;;; ----------------------------------------------------------------- npm

(define (npm-platform-ok? meta)
  "Keep the package if it is not platform-specific or if it fits
x86_64-linux-glibc (the os/cpu/libc fields in package-lock.json)."
  (define (ok? key want)
    ;; gulie:suppress unused-variable
    (match (assoc-ref meta key)
      (#f #t)
      ((? vector? v) (member want (vector->list v)))
      (_ #t)))
  (and (ok? "os" "linux") (ok? "cpu" "x64") (ok? "libc" "glibc")))

(define (integrity->hash integrity)
  ;; gulie:suppress unused-variable
  (match (string-split integrity #\-)
    (("sha512" b64) (content-hash (base64-decode b64) sha512))
    (_ (error "unknown integrity in package-lock.json:" integrity))))

(define (npm-lock-sources lockfile)
  "List of (PATH-IN-node_modules . origin) from package-lock.json (v2/v3)."
  (let* ((lock (call-with-input-file lockfile json->scm))
         (pkgs (assoc-ref lock "packages")))
    (filter-map
     ;; gulie:suppress unused-variable
     (match-lambda
       (("" . _) #f)                    ;root project
       ((path . meta)
        (and (assoc-ref meta "resolved")
             (npm-platform-ok? meta)
             (cons path
                   (origin
                     (method url-fetch)
                     (uri (assoc-ref meta "resolved"))
                     (file-name (string-append
                                 (string-map (lambda (c)
                                               (if (memv c '(#\/ #\@)) #\_ c))
                                             path)
                                 ".tgz"))
                     (hash (integrity->hash (assoc-ref meta "integrity"))))))))
     pkgs)))

(define* (npm-app-builder sources package-name bins
                          #:key (node node-lts) (patchelf-libs '())
                          (environment '()) (post-install #f))
  "Build gexp (trivial-build-system): unpack SOURCES (from
npm-lock-sources) into $out/lib/node_modules at the lockfile paths — which
is exactly the `npm ci` layout — and create
$out/bin/<name> → `exec node <js>`.
BINS is a list of (name . js-path inside package PACKAGE-NAME).  Install
scripts are not run (as with --ignore-scripts).  PATCHELF-LIBS (glibc
first): native ELFs from optionalDependencies are relinked to the store.
ENVIRONMENT is a list of (VARIABLE . VALUE) that the bin wrappers export
unless the caller has set VARIABLE.  POST-INSTALL is a gexp run last,
with the same modules (e.g. to generate shell completions with the
installed bin)."
  (define exports
    (string-concatenate
     (map (match-lambda
            ((var . value)
             (string-append "export " var "=\"${" var "-" value "}\"\n")))
          environment)))
  (with-imported-modules '((guix build utils) (guix elf))
    #~(begin
        (use-modules (guix build utils) (guix elf) (ice-9 popen)
                     (ice-9 rdelim) (ice-9 binary-ports)
                     (srfi srfi-1) (srfi srfi-26))
        (setenv "PATH" (string-append #$tar "/bin:" #$gzip "/bin:"
                                      #$patchelf "/bin"))
        (let ((lib (string-append #$output "/lib"))
              (bin (string-append #$output "/bin")))
          (for-each
           (lambda (entry)
             (let ((dir (string-append lib "/" (car entry))))
               (mkdir-p dir)
               ;; an npm tarball's top dir is usually package/, not always
               (invoke "tar" "-xzf" (cdr entry) "-C" dir
                       "--strip-components=1" "--no-same-owner"
                       "--no-same-permissions")))
           (list #$@(map (match-lambda
                           ((path . origin) #~(cons #$path #$origin)))
                         sources)))
          #$@(if (null? patchelf-libs)
                 #~()
                 #~((#$(patchelf-phase patchelf-libs)
                     #:outputs (list (cons "out" #$output)))))
          (mkdir-p bin)
          (for-each
           (lambda (b)
             (let ((w (string-append bin "/" (car b))))
               (call-with-output-file w
                 (lambda (p)
                   #$(if (string-null? exports)
                         #~(format p "#!~a/bin/sh~%exec ~a/bin/node ~a/node_modules/~a/~a \"$@\"~%"
                                   #$bash-minimal #$node lib #$package-name (cdr b))
                         #~(format p "#!~a/bin/sh~%~aexec ~a/bin/node ~a/node_modules/~a/~a \"$@\"~%"
                                   #$bash-minimal #$exports #$node lib
                                   #$package-name (cdr b)))))
               (chmod w #o555)))
           '#$bins)
          #$@(if post-install #~(#$post-install) #~())))))

;;; -------------------------------------------------------------- python

(define %wheel-rx
  ;; name-ver(-build)?-pytag-abitag-plattag.whl
  (make-regexp "^[^-]+-[^-]+(-[0-9][^-]*)?-([^-]+)-([^-]+)-([^-]+)\\.whl$"))

(define (wheel-score file pyver)
  "Higher is better; #f means the wheel does not fit CPython PYVER
(\"312\") on x86_64 manylinux (Guix glibc 2.41)."
  (let ((m (regexp-exec %wheel-rx file)))
    (and m
         (let* ((py   (string-split (match:substring m 2) #\.))
                (abi  (string-split (match:substring m 3) #\.))
                (plat (string-split (match:substring m 4) #\.))
                (cp   (string-append "cp" pyver))
                (plat-ok
                 (any (lambda (p)
                        (or (string=? p "any")
                            (and (string-suffix? "_x86_64" p)
                                 (or (string-prefix? "manylinux" p)
                                     (string=? p "linux_x86_64")))))
                      plat))
                (py-ok (or (member cp py)
                           (any (lambda (t) (string-prefix? "py3" t)) py)
                           (and (member "abi3" abi)
                                (any (lambda (t)
                                       (and (string-prefix? "cp3" t)
                                            (<= (string->number (substring t 2))
                                                (string->number pyver))))
                                     py))))
                (abi-ok (or (member "none" abi) (member "abi3" abi)
                            (member cp abi))))
           (and plat-ok py-ok abi-ok
                (+ (if (member cp abi) 4 0)
                   (if (member "abi3" abi) 2 0)
                   (if (member "any" plat) 0 1)))))))

(define (read-pylock file)
  "Parse pylock.toml with the Guix parser.  (guix build toml) does not yet
support arrays of tables, so [[packages]] headers are rewritten as
[packages.pNNNN] (preserving order), yielding a table of tables.
uv does not write nested [[packages.*]] (wheels is an inline array)."
  (let* ((text (call-with-input-file file get-string-all))
         (n 0)
         (text (regexp-substitute/global
                #f (make-regexp "^\\[\\[packages\\]\\]$" regexp/newline) text
                'pre (lambda (m)
                       (set! n (+ n 1))
                       (format #f "[packages.p~4,'0d]" n))
                'post))
         (lock (parse-toml text)))
    (map cdr (sort (assoc-ref lock "packages")
                   (lambda (a b) (string<? (car a) (car b)))))))

(define (pylock-wheels lockfile pyver)
  "List of wheel origins from pylock.toml (PEP 751) for CPython PYVER
(\"312\").  A package without a suitable wheel is an error (build the
sdist with a separate Guix recipe, not here)."
  (let ((packages (read-pylock lockfile)))
    (map
     (lambda (pkg)
       (let* ((name   (assoc-ref pkg "name"))
              (wheels (or (assoc-ref pkg "wheels") '()))
              (scored (filter-map
                       (lambda (w)
                         (let* ((url  (assoc-ref w "url"))
                                (file (basename url))
                                (s    (wheel-score file pyver)))
                           (and s (list s file url
                                        (assoc-ref (assoc-ref w "hashes")
                                                   "sha256")))))
                       wheels)))
         ;; gulie:suppress unused-variable
         (match (sort scored (lambda (a b) (> (car a) (car b))))
           (((_ file url sha) . _)
            (origin
              (method url-fetch)
              (uri url)
              (file-name file)
              (sha256 (base16-string->bytevector sha))))
           (()
            (error "no suitable wheel in pylock.toml for" name)))))
     packages)))

(define (python-app-builder wheels python libs)
  "Build gexp (trivial-build-system): a venv in $out on PYTHON (from
sem packages toolchains); the WHEELS are installed without network and
without dependency resolution (the lockfile has settled everything).  The
RUNPATH of every .so gets lib/ of LIBS appended — what manylinux considers
\"system\" (libstdc++/libgcc_s, zlib); glibc is always added.  DT_RPATH
rather than RUNPATH: see force-rpath? in (sem build binary)."
  (with-imported-modules '((guix build utils) (guix elf))
    #~(begin
        (use-modules (guix build utils) (guix elf) (ice-9 popen)
                     (ice-9 rdelim) (ice-9 binary-ports)
                     (srfi srfi-1) (srfi srfi-26))
        (setenv "HOME" "/tmp")
        (setenv "PATH" (string-append #$patchelf "/bin"))
        (let ((py (string-append #$python "/bin/python3"))
              ;; A fresh directory: without a chroot (a rootless daemon)
              ;; /tmp is shared with other builds.
              (wheels (mkdtemp "/tmp/wheels-XXXXXX")))
          (invoke py "-m" "venv" "--without-pip" #$output)
          ;; pip identifies a wheel by its file name; in the store the name
          ;; is prefixed with the hash (32 chars + "-"), hence a symlink
          ;; under the real name.
          (for-each (lambda (w)
                      (symlink w (string-append wheels "/"
                                                (string-drop (basename w) 33))))
                    (list #$@wheels))
          (apply invoke py "-m" "pip" "--python"
                 (string-append #$output "/bin/python")
                 "install" "--disable-pip-version-check" "--no-index"
                 "--no-deps" "--no-compile"
                 (find-files wheels "\\.whl$")))
        (#$(patchelf-phase (cons glibc libs) #:force-rpath? #t)
         #:outputs (list (cons "out" #$output))))))

;;; ----------------------------------------------------------------- jvm

(define (jar-lock-sources lockfile)
  "Origins of the jars in LOCKFILE (\"URL<TAB>sha256\" lines, # comments), in
classpath order."
  (filter-map
   (lambda (line)
     (and (not (string-null? line))
          (not (string-prefix? "#" line))
          ;; gulie:suppress unused-variable
          (match (string-split line #\tab)
            ((url hex)
             (origin
               (method url-fetch)
               (uri url)
               ;; Store names reject "%": "0.34.0%2B40" becomes "0.34.0+40".
               (file-name (uri-decode (basename url)))
               (hash (content-hash (base16-string->bytevector hex) sha256))))
            (_ (error "bad line in" lockfile line)))))
   (string-split (call-with-input-file lockfile get-string-all) #\newline)))

(define* (jvm-app-builder jars command main-class jdk
                          #:key (jdk-output "jdk") (jvm-options '()))
  "Build gexp (trivial-build-system): $out/share/COMMAND/lib holds JARS
(from jar-lock-sources; numbered, so the classpath keeps their order), and
$out/bin/COMMAND runs MAIN-CLASS on the JDK-OUTPUT output of JDK.  The
classpath and JVM-OPTIONS go to a java argument file (java @file)."
  (with-imported-modules '((guix build utils))
    #~(begin
        (use-modules (guix build utils) (ice-9 format))
        (let* ((share (string-append #$output "/share/" #$command))
               (lib (string-append share "/lib"))
               (args (string-append share "/java.args"))
               (bin (string-append #$output "/bin/" #$command))
               (cp (let loop ((jars (list #$@jars)) (i 0) (acc '()))
                     (if (null? jars)
                         (reverse acc)
                         (let ((dst (format #f "~a/~4,'0d-~a" lib i
                                            (strip-store-file-name (car jars)))))
                           (mkdir-p lib)
                           (symlink (car jars) dst)
                           (loop (cdr jars) (+ i 1) (cons dst acc)))))))
          (call-with-output-file args
            (lambda (p)
              (for-each (lambda (o) (format p "~a~%" o)) '#$jvm-options)
              (format p "-cp ~a~%" (string-join cp ":"))))
          (mkdir-p (dirname bin))
          (call-with-output-file bin
            (lambda (p)
              (format p "#!~a/bin/sh~%exec ~a/bin/java @~a ~a \"$@\"~%"
                      #$bash-minimal #$(gexp-input jdk jdk-output) args
                      #$main-class)))
          (chmod bin #o555)))))

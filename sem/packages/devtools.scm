;;; sem/packages/devtools.scm — tools used by the repository checks, and
;;; the repository's own scripts in bin/.
;;;
;;; Commit-pinned packages are updated by reviewing the upstream diff and
;;; then editing the commit and hash: their code runs on every commit.

(define-module (sem packages devtools)
  #:use-module (guix packages)
  #:use-module (guix git-download)
  #:use-module (guix gexp)
  #:use-module (guix build-system copy)
  #:use-module ((guix licenses) #:prefix license:)
  #:use-module (gnu packages guile)
  #:use-module (gnu packages bash)
  #:use-module (gnu packages python)
  #:use-module (gnu packages python-crypto)
  #:use-module ((gnu packages ssh) #:select (openssh))
  #:use-module ((gnu packages python-web) #:select (awscli-2))
  #:use-module ((sem packages binaries) #:select (babashka-bin)))

(define-public gulie
  (let ((commit "8f43730a2b4b87a5694cf406e0fb68b3335a36c8")
        (revision "0"))
    (package
      (name "gulie")
      (version (git-version "0.0.0" revision commit))
      (source
       (origin
         (method git-fetch)
         (uri (git-reference
               (url "https://git.teralink.net/tribes/gulie.git")
               (commit commit)))
         (file-name (git-file-name name version))
         (sha256
          (base32 "11kcs4mwhbafv2gzj0s6dnif5rsclzsicj1a3zfbn3fvsf7fkfik"))))
      (build-system copy-build-system)
      (arguments
       (list
        ;; Modules only: bin/gulie finds them relative to itself, which
        ;; breaks in the store.  bin/gulie-run in sysconfig starts the
        ;; linter inside `guix repl', where the Guix modules that the
        ;; linted code imports are on the load path.
        #:install-plan #~'(("gulie" "share/guile/site/3.0/gulie"))
        #:phases
        #~(modify-phases %standard-phases
            (add-before 'install 'check
              (lambda* (#:key tests? #:allow-other-keys)
                (when tests?
                  (invoke "guile" "--no-auto-compile" "-L" "."
                          "-s" "test/run-tests.scm")))))))
      (native-inputs (list guile-3.0))
      (home-page "https://git.teralink.net/tribes/gulie")
      (synopsis "Linter and formatter for Guile Scheme")
      (description "Gulie checks Guile source files for formatting problems
(line length, tabs, trailing whitespace, blank lines, comment style) and,
through the Guile compiler, for unused and unbound variables, unused
modules, arity mismatches and bad format strings.")
      (license license:bsd-2))))

(define-public sem-kdbx-check
  ;; bin/sem-kdbx-check of this repository: compares the KeePassXC
  ;; database with secrets/registry.sexp.  Tests: tests/kdbx-check/.
  (package
    (name "sem-kdbx-check")
    (version "0.1")
    (source (local-file (string-append
                         (dirname (dirname (dirname
                                            (search-path %load-path
                                                         "sem/packages/devtools.scm"))))
                         "/bin/sem-kdbx-check")))
    (build-system copy-build-system)
    (arguments
     (list
      #:install-plan #~'(("sem-kdbx-check" "bin/"))
      #:phases
      #~(modify-phases %standard-phases
          (add-after 'install 'wrap
            (lambda _
              ;; local-file keeps no mode bits
              (chmod (string-append #$output "/bin/sem-kdbx-check") #o555)
              (wrap-program (string-append #$output "/bin/sem-kdbx-check")
                `("GUIX_PYTHONPATH" ":" prefix
                  (,(getenv "GUIX_PYTHONPATH")))))))))
    (inputs (list bash-minimal python python-pykeepass))
    (home-page #f)
    (synopsis "Check a KeePassXC database against the secrets registry")
    (description "Reads secrets/registry.sexp as data and the KeePassXC
database with pykeepass; reports missing entries and values whose length or
sha256 prefix differs from secrets/value-hashes.tsv, without printing
values.")
    (license license:gpl3+)))

(define-public sem-aws-session
  ;; bin/sem-aws-session of this repository: throwaway EC2 instances for
  ;; agent sessions.  Tests: tests/aws-session/.
  (package
    (name "sem-aws-session")
    (version "0.1")
    (source (local-file (string-append
                         (dirname (dirname (dirname
                                            (search-path %load-path
                                                         "sem/packages/devtools.scm"))))
                         "/bin/sem-aws-session")))
    (build-system copy-build-system)
    (arguments
     (list
      #:install-plan #~'(("sem-aws-session" "bin/"))
      #:phases
      #~(modify-phases %standard-phases
          (add-after 'install 'wrap
            (lambda _
              (let ((bin (string-append #$output "/bin/sem-aws-session")))
                ;; local-file keeps no mode bits
                (chmod bin #o555)
                (substitute* bin
                  (("^#!/usr/bin/env bb")
                   (string-append "#!" #$(this-package-input "babashka-bin")
                                  "/bin/bb")))
                ;; `aws' on PATH stays a lookup: on the host that is the
                ;; wrapper that reads the admin key from KeePassXC
                ;; (home/secrets.scm); the script asks it once per run and
                ;; makes the calls with the store's aws CLI.  ssh-keygen
                ;; comes after whatever PATH has.
                (wrap-program bin
                  `("SEM_AWS_CLI" =
                    (,(string-append #$(this-package-input "awscli") "/bin/aws")))
                  `("PATH" ":" suffix
                    (,(string-append #$(this-package-input "openssh")
                                     "/bin"))))))))))
    (inputs (list bash-minimal babashka-bin openssh awscli-2))
    (home-page #f)
    (synopsis "Throwaway EC2 instances with keys scoped to one instance")
    (description "@command{sem-aws-session up NAME} creates an EC2 instance,
its SSH key, security group and Elastic IP, and an IAM user that may only
start and stop that instance, and writes their credentials to
@file{.aws-sessions/NAME.json} for an agent session;
@command{sem-aws-session down NAME} deletes all of it.")
    (license license:gpl3+)))

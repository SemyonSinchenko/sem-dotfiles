;;; sem/services/emacs.scm — several Emacsen, each with its own Guix profile.
;;;
;;; Instead of a single elpa/ and `package-load-list': each profile (ide,
;;; desktop, minimal, ...) is a separate store `profile' with its own set
;;; of elisp packages and CLI dependencies.  The `emacs-<name>' launcher
;;; reads <profile>/etc/profile (EMACSLOADPATH, EMACSNATIVELOADPATH, PATH)
;;; and starts Emacs from that profile, so one profile's packages are not
;;; visible to another.  `emacsclient-<name>' talks to the profile daemon's
;;; socket.
;;;
;;; Development mode for own packages: SEM_EMACS_DEV_PATH=dir1:dir2 puts
;;; the working-copy directories in EMACSLOADPATH *before* the profile;
;;; same Emacs, same profile, but the library loads from the working copy.
;;;
;;; No own files or state: rollback is `guix home roll-back'.

(define-module (sem services emacs)
  #:use-module (gnu home services)
  #:use-module (gnu services)
  #:use-module (gnu packages bash)
  #:use-module (guix gexp)
  #:use-module (guix packages)
  #:use-module (guix profiles)
  #:use-module (guix records)
  #:use-module (guix build-system trivial)
  #:use-module ((guix licenses) #:prefix license:)
  #:use-module (srfi srfi-1)
  #:export (emacs-profile
            emacs-profile?
            emacs-profile-name
            emacs-profile-server-name
            emacs-profile-manifest
            emacs-profile->profile
            emacs-launchers
            home-emacs-profiles-configuration
            home-emacs-profiles-service-type))

;; gulie:suppress unused-variable
(define-record-type* <emacs-profile> emacs-profile make-emacs-profile
  emacs-profile?
  (name        emacs-profile-name)               ;"desktop"
  (manifest    emacs-profile-manifest)           ;<manifest>
  ;; Daemon socket name (server-name); "server" is the default socket,
  ;; which plain `emacsclient' uses (EDITOR, alias ec).
  (server-name emacs-profile-server-name (default #f))
  ;; Arguments the launcher always passes before the user's, e.g. an init
  ;; file of a non-default config.  Shell words: $HOME and ${VAR:-…}
  ;; expand when the launcher runs.
  (arguments   emacs-profile-arguments (default '())))

;; gulie:suppress unused-variable
(define-record-type* <home-emacs-profiles-configuration>
  home-emacs-profiles-configuration make-home-emacs-profiles-configuration
  home-emacs-profiles-configuration?
  (profiles home-emacs-profiles (default '()))
  ;; The profile that gets the plain names `emacs' and `emacsclient'.
  (default  home-emacs-default (default #f)))

(define (emacs-profile->profile ep)
  ;; Default hooks are needed: emacs-subdirs writes site-lisp/subdirs.el,
  ;; without which packages in subdirectories don't get into load-path.
  (profile
    (name (string-append "emacs-" (emacs-profile-name ep)))
    (content (emacs-profile-manifest ep))))

(define (emacs-launchers config)
  "Package with the emacs-<name> and emacsclient-<name> launchers of all
profiles."
  (define eps (home-emacs-profiles config))
  (define default (home-emacs-default config))
  (package
    (name "sem-emacs-launchers")
    (version "0")
    (source #f)
    (build-system trivial-build-system)
    (arguments
     (list
      #:modules '((guix build utils))
      #:builder
      #~(begin
          (use-modules (guix build utils))
          (define bin (string-append #$output "/bin"))
          (define sh (string-append #$bash-minimal "/bin/sh"))
          (define (write-script file text)
            (call-with-output-file file
              (lambda (p) (display text p)))
            (chmod file #o555))
          (define (emacs-script name prof args)
            (string-append
             "#!" sh "\n"
             "# Emacs of profile " name " (" prof ")\n"
             "export SEM_EMACS_PROFILE=" name "\n"
             "GUIX_PROFILE=" prof "; . " prof "/etc/profile\n"
             "if [ -n \"$SEM_EMACS_DEV_PATH\" ]; then\n"
             "  EMACSLOADPATH=\"$SEM_EMACS_DEV_PATH:$EMACSLOADPATH\"\n"
             "fi\n"
             "export EMACSLOADPATH\n"
             "exec " prof "/bin/emacs"
             (string-concatenate
              (map (lambda (a) (string-append " \"" a "\"")) args))
             " \"$@\"\n"))
          (define (client-script name prof server)
            (string-append
             "#!" sh "\n"
             "exec " prof "/bin/emacsclient"
             (if server (string-append " -s " server) "")
             " \"$@\"\n"))
          (mkdir-p bin)
          (for-each
           (lambda (entry)
             (let ((name (car entry)) (prof (cadr entry)) (server (caddr entry))
                   (args (cadddr entry)))
               (write-script (string-append bin "/emacs-" name)
                             (emacs-script name prof args))
               (write-script (string-append bin "/emacsclient-" name)
                             (client-script name prof server))))
           (list #$@(map (lambda (ep)
                           #~(list #$(emacs-profile-name ep)
                                   #$(emacs-profile->profile ep)
                                   #$(emacs-profile-server-name ep)
                                   '#$(emacs-profile-arguments ep)))
                         eps)))
          #$@(if default
                 (list #~(begin
                           (symlink #$(string-append "emacs-" default)
                                    (string-append bin "/emacs"))
                           (symlink #$(string-append "emacsclient-" default)
                                    (string-append bin "/emacsclient"))))
                 '()))))
    (home-page #f)
    (synopsis "Launchers for per-profile Emacs instances")
    (description "Launchers emacs-<profile> and emacsclient-<profile>.")
    (license license:gpl3+)))

(define home-emacs-profiles-service-type
  (service-type
   (name 'home-emacs-profiles)
   (extensions
    (list (service-extension home-profile-service-type
                             (lambda (config) (list (emacs-launchers config))))))
   (default-value (home-emacs-profiles-configuration))
   (description "Several Emacsen on separate Guix profiles and the
emacs-<profile>/emacsclient-<profile> launchers.")))

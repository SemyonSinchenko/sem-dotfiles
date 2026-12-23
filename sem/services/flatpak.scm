;;; sem/services/flatpak.scm — desired Flatpak applications (--user).
;;;
;;; The executor is the host's flatpak (explicit path, /usr/bin/flatpak):
;;; Guix doesn't install Flatpak apps itself, it only describes what should
;;; be installed.  No state: on activation, for each application we run
;;;   flatpak install --user --noninteractive --or-update <remote> <app>
;;; (idempotent).  Before that, remotes: for each one
;;;   flatpak remote-add --user --if-not-exists <name> <url .flatpakrepo>
;;; (a fresh Silverblue 45 has no flathub at all).  prune? (default #f)
;;; removes installed --user apps that are not in the list; off, because
;;; removal only partially wipes ~/.var/app data and can't be rolled back.
;;; Overrides are files from the repository (flatpak/overrides/<app>) in
;;; ~/.local/share/flatpak/overrides/ (flatpak reads them at startup).
;;; ~/.config/sem/flatpak-apps lists the declared ids (for bin/sem-audit).
;;;
;;; Without flatpak on the machine (sandbox) activation only prints the
;;; commands.

(define-module (sem services flatpak)
  #:use-module (gnu home services)
  #:use-module (gnu services)
  #:use-module (guix gexp)
  #:use-module (guix records)
  #:use-module (srfi srfi-1)
  #:export (flatpak-app
            flatpak-app?
            home-flatpak-configuration
            home-flatpak-service-type))

;; gulie:suppress unused-variable
(define-record-type* <flatpak-app> flatpak-app make-flatpak-app
  flatpak-app?
  (id       flatpak-app-id)                       ;"org.keepassxc.KeePassXC"
  (remote   flatpak-app-remote (default "flathub"))
  ;; file-like or #f: contents of ~/.local/share/flatpak/overrides/<id>
  (override flatpak-app-override (default #f)))

;; gulie:suppress unused-variable
(define-record-type* <home-flatpak-configuration>
  home-flatpak-configuration make-home-flatpak-configuration
  home-flatpak-configuration?
  (flatpak  home-flatpak-binary (default "/usr/bin/flatpak"))
  (apps     home-flatpak-apps (default '()))
  ;; ((name . URL of the .flatpakrepo file) ...) — --user remotes.
  (remotes  home-flatpak-remotes
            (default '(("flathub"
                        . "https://dl.flathub.org/repo/flathub.flatpakrepo"))))
  (prune?   home-flatpak-prune? (default #f))
  ;; Override for all applications (the "global" file), file-like or #f.
  (global-override home-flatpak-global-override (default #f)))

(define (flatpak-files config)
  (append
   (filter-map (lambda (app)
                 (and (flatpak-app-override app)
                      (list (string-append ".local/share/flatpak/overrides/"
                                           (flatpak-app-id app))
                            (flatpak-app-override app))))
               (home-flatpak-apps config))
   (if (home-flatpak-global-override config)
       (list (list ".local/share/flatpak/overrides/global"
                   (home-flatpak-global-override config)))
       '())
   ;; The declared list, one id per line, for bin/sem-audit (it reports
   ;; installed --user apps that are not declared).
   (list (list ".config/sem/flatpak-apps"
               (plain-file "flatpak-apps"
                           (string-concatenate
                            (map (lambda (app)
                                   (string-append (flatpak-app-id app) "\n"))
                                 (home-flatpak-apps config))))))))

(define (flatpak-activation config)
  (let ((flatpak (home-flatpak-binary config))
        (apps    (map (lambda (a) (list (flatpak-app-remote a) (flatpak-app-id a)))
                      (home-flatpak-apps config)))
        (prune?  (home-flatpak-prune? config))
        (remotes (home-flatpak-remotes config)))
    #~(let* ((flatpak #$flatpak)
             (live?   (file-exists? flatpak))
             (run     (lambda args
                        (format #t "flatpak: ~a~%" (string-join args " "))
                        (if live?
                            (unless (zero? (apply system* args))
                              (format #t "flatpak: FAILED (continuing)~%"))
                            (format #t "flatpak: (no ~a, skipped)~%"
                                    flatpak)))))
        (for-each (lambda (r)
                    (run flatpak "remote-add" "--user" "--if-not-exists"
                         (car r) (cdr r)))
                  '#$remotes)
        (for-each (lambda (app)
                    (run flatpak "install" "--user" "--noninteractive"
                         "--or-update" (car app) (cadr app)))
                  '#$apps)
        (when #$prune?
          (let* ((wanted (map cadr '#$apps))
                 (port   (and live?
                              ((@ (ice-9 popen) open-pipe*) "r" flatpak "list" "--user"
                                          "--app" "--columns=application")))
                 (have   (if port
                             (let loop ((acc '()))
                               (let ((line ((@ (ice-9 rdelim) read-line) port)))
                                 (if (eof-object? line)
                                     (begin ((@ (ice-9 popen) close-pipe) port) acc)
                                     (loop (cons line acc)))))
                             '())))
            (for-each (lambda (id)
                        (unless (member id wanted)
                          (run flatpak "uninstall" "--user"
                               "--noninteractive" id)))
                      have))))))

(define home-flatpak-service-type
  (service-type
   (name 'home-flatpak)
   (extensions
    (list (service-extension home-files-service-type flatpak-files)
          (service-extension home-activation-service-type
                             flatpak-activation)))
   (compose concatenate)
   (extend (lambda (config apps)
             (home-flatpak-configuration
              (inherit config)
              (apps (append (home-flatpak-apps config) apps)))))
   (default-value (home-flatpak-configuration))
   (description "Desired Flatpak applications (--user) and their overrides.")))

;;; home/configs.scm — configs of three categories, one example each.
;;;
;;; 1. Static: ghostty — a file from dotfiles/ in the store, symlinked.
;;; 2. Modified by the application: Nextcloud — keys are merged into the
;;;    live nextcloud.cfg on activation (sem/services/merge.scm).
;;; 3. Secret: rclone — the semdav remote comes entirely from
;;;    RCLONE_CONFIG_SEMDAV_* variables; non-secret ones are here, the
;;;    password comes from the rclone wrapper generated from the secrets
;;;    registry; no rclone.conf needed.

(define-module (home configs)
  #:use-module (gnu home services)
  #:use-module (guix gexp)
  #:use-module (sem services merge)
  #:export (%config-services))

(define %repo
  ;; Repository root (the directory above home/), absolute path.
  ;; canonicalize: with `-L .` search-path yields "./home/..." (seen in a VM: ~/.emacs.d -> ./emacs)
  (canonicalize-path (dirname (dirname (search-path %load-path "home/configs.scm")))))

(define %config-services
  (list
   ;; 1. static
   (simple-service 'ghostty-config home-xdg-configuration-files-service-type
                   `(("ghostty/config"
                      ,(local-file (string-append %repo "/dotfiles/ghostty/config")
                                   "ghostty-config"))))
   ;; 2. modified by the application
   (simple-service 'nextcloud-config home-merge-service-type
                   '((ini ".config/Nextcloud/nextcloud.cfg"
                          (("General"
                            ("optionalServerNotifications" . "false")
                            ("showCallNotifications" . "false")
                            ("monoIcons" . "true")
                            ("launchOnSystemStartup" . "true"))))))
   ;; 3. secret: only the non-secret part of the remote.  The server is
   ;; the WebDAV of sem-assistant (also used by Orgzly and organice); the
   ;; password is WEBDAV_PASSWORD in the registry.
   (simple-service 'rclone-semdav home-environment-variables-service-type
                   '(("RCLONE_CONFIG_SEMDAV_TYPE" . "webdav")
                     ("RCLONE_CONFIG_SEMDAV_VENDOR" . "other")
                     ("RCLONE_CONFIG_SEMDAV_URL" . "https://org.semsinchenko.com/")
                     ("RCLONE_CONFIG_SEMDAV_USER" . "orgzly")))
   ;; 3. secret: the aws CLI gets its keys (AWS_ACCESS_KEY_ID,
   ;; AWS_SECRET_ACCESS_KEY) from the wrapper generated from the registry;
   ;; only the region is here.
   (simple-service 'aws-region home-environment-variables-service-type
                   '(("AWS_DEFAULT_REGION" . "us-east-1")))))

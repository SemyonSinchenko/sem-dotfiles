;;; sem/secrets/generate.scm — everything derived from the secrets registry.
;;;
;;; Pure "registry -> text" functions; home/secrets.scm (home-files) turns
;;; them into files.
;;;
;;; 1. Tool wrappers: per-process key delivery.  The `NAME' wrapper fetches
;;;    only consumer NAME's keys from KeePassXC (Secret Service,
;;;    `secret-tool lookup'), exports them and execs the real NAME (next
;;;    in PATH).  No global exports.
;;; 2. Variable lists for dev containers: NAMES only (the container gets
;;;    the values from the launcher wrapper's environment).
;;; 3. git: per-directory includeIf + core.sshCommand with that directory's
;;;    key.
;;; 4. ~/.ssh/config without typos (the "Host hithub" block disappears:
;;;    blocks are built from the registry).
;;; 5. List of public keys for ~/.ssh/keys/.

(define-module (sem secrets generate)
  #:use-module (sem secrets registry)
  #:use-module (ice-9 match)
  #:use-module (srfi srfi-1)
  #:export (wrapped-consumers
            wrapper-script
            container-env-list
            git-include-files
            git-config-includes
            ssh-config
            public-key-files
            %lookup-command))

;;; ----------------------------------------------------------- wrappers

;; How to fetch a value by KeePassXC entry path.  KeePassXC (FdoSecrets)
;; gives every item the attribute Path = "/group/.../title": a leading
;; slash, relative to the group exposed to the Secret Service (KeePassXC
;; 2.8.0, src/fdosecrets/objects/Item.cpp, Item::path).  Registry :vault
;; values have no leading slash; the wrappers add it.  The exposed group
;; is Root/Secret-Service-Integration and :vault is relative to it
;; (secrets/README.md, "Database layout").  Overridden by SEM_SECRET_LOOKUP
;; (it gets "/<vault>").
(define %lookup-command "secret-tool lookup Path")

(define (consumer-command? sym)
  ;; A host command consumer: no ":" (not project:/server:/phone:...).
  (not (string-index (symbol->string sym) #\:)))

(define (wrapped-consumers secrets)
  "Host commands to which the registry grants at least one env secret."
  (sort (delete-duplicates
         (append
          (filter (lambda (c)
                    (and (consumer-command? c)
                         (pair? (env-exports-for-consumer secrets c))))
                  (append-map secret-consumers secrets))
          (if (pair? (rclone-exports secrets 'rclone)) '(rclone) '())))
        (lambda (a b) (string<? (symbol->string a) (symbol->string b)))))

(define (rclone-exports secrets command)
  ;; rclone:<remote> -> RCLONE_CONFIG_<REMOTE>_PASS (rclone expects obscured).
  (if (eq? command 'rclone)
      (filter-map
       (lambda (s)
         (any (lambda (c)
                (let ((str (symbol->string c)))
                  (and (string-prefix? "rclone:" str)
                       (memq (secret-status s) '(live))
                       (eq? (secret-kind s) 'env)
                       (list (string-append
                              "RCLONE_CONFIG_"
                              (string-upcase
                               (string-map (lambda (ch) (if (char=? ch #\-) #\_ ch))
                                           (substring str 7)))
                              "_PASS")
                             (secret-ref s 'vault)))))
              (secret-consumers s)))
       secrets)
      '()))

(define (shell-quote str)
  (string-append "'" (string-join (string-split str #\') "'\\''") "'"))

(define* (wrapper-script secrets consumer
                         #:key (command (symbol->string consumer))
                         (prelude ""))
  "Text of the /bin/sh wrapper for consumer CONSUMER (a symbol): the
consumer's keys, then exec of the real COMMAND.  PRELUDE is lines placed
right after the header."
  (let* ((exports (env-exports-for-consumer secrets consumer))
         (rclone  (rclone-exports secrets consumer))
         ;; All env secrets in the registry (live and dead) except our own:
         ;; they are not inherited from the parent (e.g. the Emacs daemon).
         (foreign (lset-difference
                   string=?
                   (filter-map (lambda (s)
                                 (and (eq? (secret-kind s) 'env)
                                      (symbol->string (secret-name s))))
                               secrets)
                   (map car exports))))
    (string-append
     "#!/bin/sh\n"
     "# Generated from secrets/registry.sexp (sem/secrets/generate.scm).\n"
     "# Gives " (symbol->string consumer) " only its own keys, for the process lifetime.\n"
     (if (null? foreign) ""
         (string-append "unset " (string-join foreign " ") "\n"))
     prelude
     "# real " command ": next in PATH after the wrappers directory\n"
     "self=$(cd \"$(dirname \"$0\")\" && pwd)\n"
     "PATH_REAL=$(printf %s \"$PATH\" | tr : '\\n' | grep -vx \"$self\" | paste -sd: -)\n"
     "real=$(PATH=$PATH_REAL command -v " command ") || {\n"
     "  echo \"" command ": real command not found\" >&2; exit 127; }\n"
     "lookup=${SEM_SECRET_LOOKUP:-" %lookup-command "}\n"
     "__get() {  # name vault-path\n"
     "  v=$($lookup \"$2\" 2>/dev/null) || {\n"
     "    echo \"" command ": no secret $1 ($2) in KeePassXC - database locked?\" >&2; return 0; }\n"
     "  export \"$1=$v\"\n"
     "}\n"
     (string-concatenate
      (map (match-lambda
             ((var . vault)
              (string-append "__get " var " " (shell-quote (string-append "/" vault)) "\n")))
           exports))
     (string-concatenate
      (map (match-lambda
             ((var vault)
              (string-append
               "v=$($lookup " (shell-quote (string-append "/" vault)) " 2>/dev/null) && "
               "export " var "=\"$(printf %s \"$v\" | \"$real\" obscure -)\"\n")))
           rclone))
     "unset v\n"
     "exec \"$real\" \"$@\"\n")))

;;; ------------------------------------------------------ dev containers

(define (container-env-list secrets launcher)
  "Names of the variables that launcher LAUNCHER (run-claude, ...) passes
into the container.  No values."
  (string-append
   "# " (symbol->string launcher) ": variables for the container (names only).\n"
   "# Generated from secrets/registry.sexp.\n"
   (string-concatenate
    (map (lambda (e) (string-append (car e) "\n"))
         (env-exports-for-consumer secrets launcher)))))

;;; ----------------------------------------------------------------- git

(define (ssh-auth-with-dirs secrets)
  (filter (lambda (s)
            (and (memq (secret-kind s) '(ssh-auth))
                 (eq? (secret-status s) 'live)
                 (pair? (secret-ref s 'git-dirs '()))))
          secrets))

(define (signing-key-for s secrets)
  ;; :signing-key is the name of the ssh-sign secret for the same directories.
  (let ((name (secret-ref s 'signing-key)))
    (and name
         (find (lambda (x) (and (eq? (secret-name x) name)
                                (eq? (secret-status x) 'live)))
               secrets))))

(define (git-include-files secrets)
  "List of (file-name . text) for ~/.config/git/keys/."
  (map (lambda (s)
         (let* ((name (symbol->string (secret-name s)))
                (sign (signing-key-for s secrets)))
           (cons (string-append name ".inc")
                 (string-append
                  "# Generated from secrets/registry.sexp (" name ").\n"
                  "[core]\n"
                  "    sshCommand = ssh -o IdentitiesOnly=yes -i ~/.ssh/keys/" name ".pub\n"
                  (if sign
                      (string-append
                       "[user]\n"
                       "    signingkey = ~/.ssh/keys/"
                       (symbol->string (secret-name sign)) ".pub\n"
                       "[gpg]\n    format = ssh\n"
                       "[commit]\n    gpgsign = true\n")
                      "")))))
       (ssh-auth-with-dirs secrets)))

(define (git-config-includes secrets)
  "includeIf blocks for ~/.config/git/config (appended at the end)."
  (string-concatenate
   (append-map
    (lambda (s)
      (map (lambda (dir)
             (string-append "[includeIf \"gitdir:" dir "\"]\n"
                            "    path = keys/"
                            (symbol->string (secret-name s)) ".inc\n"))
           (secret-ref s 'git-dirs)))
    (ssh-auth-with-dirs secrets))))

;;; ----------------------------------------------------------------- ssh

(define (ssh-config secrets)
  "Text of ~/.ssh/config: Host blocks for live ssh-auth keys."
  (string-append
   "# Generated from secrets/registry.sexp - do not edit.\n"
   "# Private keys live in KeePassXC (ssh-agent when the database is unlocked);\n"
   "# only public parts are here: ssh picks the agent key by them.\n"
   (string-concatenate
    (filter-map
     (lambda (s)
       (and (eq? (secret-kind s) 'ssh-auth)
            (eq? (secret-status s) 'live)
            (let* ((name  (symbol->string (secret-name s)))
                   (hosts (append
                           (filter-map
                            (lambda (c)
                              (let ((str (symbol->string c)))
                                (cond ((string-prefix? "ssh:" str)
                                       (substring str 4))
                                      ((string=? str "git:github") "github.com")
                                      (else #f))))
                            (secret-consumers s)))))
              (and (pair? hosts)
                   (string-concatenate
                    (map (lambda (target)
                           ;; ssh:user@host sets User; github.com is git.
                           (let* ((at   (string-index target #\@))
                                  (host (if at (substring target (1+ at)) target))
                                  (user (cond (at (substring target 0 at))
                                              ((string=? host "github.com") "git")
                                              (else #f))))
                             (string-append
                              "\nHost " host "\n"
                              "    IdentityFile ~/.ssh/keys/" name ".pub\n"
                              "    IdentitiesOnly yes\n"
                              (if user (string-append "    User " user "\n") ""))))
                         hosts))))))
     secrets))))

(define (public-key-files secrets repo)
  "List of (name.pub . absolute-path) for live SSH keys whose public part
is in the repository (:public \"secrets/ssh/<name>.pub\")."
  (filter-map
   (lambda (s)
     (let ((pub (secret-ref s 'public)))
       (and (memq (secret-kind s) '(ssh-auth ssh-sign))
            (memq (secret-status s) '(live))
            pub
            (let ((path (string-append repo "/" pub)))
              (and (file-exists? path)
                   (cons (string-append (symbol->string (secret-name s)) ".pub")
                         path))))))
   secrets))

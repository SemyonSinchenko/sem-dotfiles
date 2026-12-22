;;; home/secrets.scm — everything derived from the secrets and accounts
;;; registries.
;;;
;;; The registry (secrets/registry.sexp) is read with `read' when home.scm
;;; is evaluated (sem secrets registry).  No secret values here or in the
;;; store: the wrappers fetch them from KeePassXC at launch time.
;;;
;;; Generated:
;;; - ~/.local/lib/sem-secrets/bin/<command>  — consumer wrappers
;;;   (emacs-desktop, run-claude, rclone, ...) and <agent>@<profile>;
;;; - ~/.config/sem-dev-container/env/<launcher>.list — variable names;
;;; - ~/.config/sem-dev-container/accounts.tsv — account -> directory;
;;; - ~/.config/git/config (includeIf) + ~/.config/git/keys/*.inc;
;;; - ~/.gnupg/gpg-agent.conf: commit signing with the GPG key of the
;;;   registry entry gpg-git-signing;
;;; - ~/.ssh/config (a copy, see ssh-config-activation), ~/.ssh/keys/*.pub;
;;; - activation: account state directories (0700) + static files in them.
;;; Removing a form from the registry -> after `home build' the key is gone
;;; from all consumers.

(define-module (home secrets)
  #:use-module (gnu home services)
  #:use-module (gnu home services gnupg)
  #:use-module ((gnu packages gnupg) #:select (gnupg pinentry-gnome3))
  #:use-module (guix gexp)
  #:use-module (srfi srfi-1)
  #:use-module (ice-9 match)
  #:use-module (sem secrets registry)
  #:use-module (sem secrets generate)
  #:use-module (agents accounts)
  #:export (%secret-services
            %registry
            secret-wrapped?
            %wrapper-dir))

(define %repo
  ;; canonicalize: with `-L .` search-path yields "./home/..." (seen in a VM: ~/.emacs.d -> ./emacs)
  (canonicalize-path (dirname (dirname (search-path %load-path "home/secrets.scm")))))

(define %registry
  (read-registry (or (getenv "SEM_SECRETS_REGISTRY")
                     (string-append %repo "/secrets/registry.sexp"))))

(let ((errors (validate-registry %registry)))
  (unless (null? errors)
    (error "secrets/registry.sexp:" errors)))

(define %wrapper-dir ".local/lib/sem-secrets/bin")

(define (secret-wrapped? command)
  (and (memq command (wrapped-consumers %registry)) #t))

(define (store-name str)
  ;; "@" is not allowed in store file names.
  (string-map (lambda (c) (if (char=? c #\@) #\- c)) str))

(define (executable name text)
  (computed-file (store-name name)
                 #~(begin
                     (call-with-output-file #$output
                       (lambda (p) (display #$text p)))
                     (chmod #$output #o555))))

;;; ------------------------------------------------------------ accounts

(define (account-name acc)
  (string-append (symbol->string (car acc)) "@" (symbol->string (cdr acc))))

(define (account-state-dir acc)
  ;; From the registry (oauth-state, :state-dir); "~/" -> "$HOME/".
  (let* ((name (string->symbol (account-name acc)))
         (s    (find (lambda (s) (eq? (secret-name s) name)) %registry))
         (dir  (or (and s (secret-ref s 'state-dir))
                   (string-append "~/.local/state/agents/" (account-name acc)))))
    (if (string-prefix? "~/" dir)
        (string-append "$HOME/" (substring dir 2))
        dir)))

(define (account-wrapper acc)
  (let* ((tool (car acc))
         (var  (agent-tool-config-var tool)))
    (wrapper-script
     %registry
     (string->symbol (string-append "agent:" (account-name acc)))
     #:command (agent-tool-command tool)
     #:prelude
     (string-append
      ;; other tools' directories are not inherited
      "unset " (string-join (filter-map (lambda (t) (list-ref t 2)) %agent-tools) " ")
      "\n"
      (if var
          (string-append "export " var "=\"" (account-state-dir acc) "\"\n")
          (string-append "# " (agent-tool-command tool)
                         " has no directory variable: the account only makes sense\n"
                         "# in a dev container (run-* --account), where the directory is mounted.\n"))
      "export SEM_AGENT_ACCOUNT=" (account-name acc) "\n"))))

(define (accounts-tsv)
  (string-append
   "# account\ttool\tstate directory\tvariable\n"
   (string-concatenate
    (map (lambda (acc)
           (string-append (account-name acc) "\t"
                          (symbol->string (car acc)) "\t"
                          (account-state-dir acc) "\t"
                          (or (agent-tool-config-var (car acc)) "-") "\n"))
         %accounts))))

(define (accounts-activation)
  ;; State directory 0700; the tool's static files are store symlinks.
  #~(for-each
     (lambda (entry)
       (let* ((dir (if (string-prefix? "$HOME/" (car entry))
                       (string-append (getenv "HOME") "/"
                                      (substring (car entry) 6))
                       (car entry)))
              (statics (cdr entry)))
         (unless (file-exists? dir)
           ((@ (guix build utils) mkdir-p) dir)
           (format #t "accounts: created ~a~%" dir))
         (chmod dir #o700)
         (for-each (lambda (st)
                     (let ((link (string-append dir "/" (car st))))
                       (when (or (not (false-if-exception (lstat link)))
                                 (eq? 'symlink (stat:type (lstat link))))
                         (false-if-exception (delete-file link))
                         (symlink (cdr st) link))))
                   statics)))
     (list #$@(map (lambda (acc)
                     #~(cons #$(account-state-dir acc)
                             (list #$@(map (match-lambda
                                             ((name . path)
                                              #~(cons #$name
                                                      #$(local-file
                                                         (string-append %repo "/" path)
                                                         (string-append
                                                          (symbol->string (car acc))
                                                          "-" name)))))
                                           (agent-tool-static (car acc))))))
                   %accounts))))

;;; ---------------------------------------------------------- files

(define (wrapper-files)
  (append
   (map (lambda (c)
          (list (string-append %wrapper-dir "/" (symbol->string c))
                (executable (string-append "wrap-" (symbol->string c))
                            (wrapper-script %registry c))))
        (wrapped-consumers %registry))
   (map (lambda (acc)
          (list (string-append %wrapper-dir "/" (account-name acc))
                (executable (string-append "wrap-" (account-name acc))
                            (account-wrapper acc))))
        %accounts)))

(define (container-files)
  (cons
   (list ".config/sem-dev-container/accounts.tsv"
         (plain-file "accounts.tsv" (accounts-tsv)))
   (filter-map (lambda (c)
                 (and (string-prefix? "run-" (symbol->string c))
                      (list (string-append ".config/sem-dev-container/env/"
                                           (symbol->string c) ".list")
                            (plain-file (string-append (symbol->string c) ".list")
                                        (container-env-list %registry c)))))
               (wrapped-consumers %registry))))

(define %git-signing-key
  ;; Commits are signed with the existing maintainer key (registry:
  ;; gpg-git-signing); changing the key would alarm downstream users.
  ;; The value is the one git has always used, so signatures stay the same.
  "6A8E2E93B67D219B")

(define (git-files)
  (cons
   (list ".config/git/config"
         (mixed-text-file "git-config"
                          "# Generated by guix home (home/secrets.scm).\n"
                          ;; The same name and e-mail as in every public commit.
                          "[user]\n    name = semyonsinchenko\n"
                          "    email = ssinchenko@apache.org\n"
                          ;; gpg.program: the GnuPG whose gpg-agent reads the
                          ;; gpg-agent.conf below, not whichever gpg is first
                          ;; on PATH (Fedora's or a propagated Guix one).
                          "    signingkey = " %git-signing-key "\n"
                          "[commit]\n    gpgsign = true\n"
                          "[tag]\n    gpgSign = true\n"
                          "[gpg]\n    program = " gnupg "/bin/gpg\n"
                          ;; `git diff' prints through difftastic (log -p and
                          ;; show: add --ext-diff); format-patch and magit
                          ;; stay textual.  Textual git diff: --no-ext-diff.
                          "[diff]\n    external = difft\n"
                          "[merge]\n    conflictStyle = zdiff3\n"
                          ;; github.user as in the pre-Guix ~/.gitconfig.
                          "[github]\n    user = SemyonSinchenko\n"
                          ;; Clones by HTTPS URL fetch anonymously but push
                          ;; over SSH with the KeePassXC key (Host github.com
                          ;; in ~/.ssh/config); GitHub refuses password pushes.
                          "[url \"git@github.com:\"]\n"
                          "    pushInsteadOf = https://github.com/\n"
                          (git-config-includes %registry)))
   (map (match-lambda
          ((file . text)
           (list (string-append ".config/git/keys/" file)
                 (plain-file (string-append "git-" file) text))))
        (git-include-files %registry))))

(define (ssh-files)
  (map (match-lambda
         ((file . path)
          (list (string-append ".ssh/keys/" file)
                (local-file path (string-append "ssh-" file)))))
       (public-key-files %registry %repo)))

(define (ssh-config-activation)
  ;; ~/.ssh/config is a copy, not a link into the store: the host's ssh
  ;; refuses a config file owned by anyone but the user or root, and store
  ;; files belong to the build user of an unprivileged guix-daemon.  The
  ;; copy is renamed into place, so an old link is replaced, not written
  ;; through.
  (let ((config (plain-file "ssh-config" (ssh-config %registry))))
    #~(let* ((dir (string-append (getenv "HOME") "/.ssh"))
             (dst (string-append dir "/config"))
             (tmp (string-append dst ".guix-new")))
        (unless (file-exists? dir)
          (mkdir dir #o700))
        (when (file-exists? tmp)
          (delete-file tmp))
        (copy-file #$config tmp)
        (chmod tmp #o600)
        (rename-file tmp dst))))

(define %secret-services
  (list
   (simple-service 'sem-secrets-files home-files-service-type
                   (append (wrapper-files) (container-files)
                           (git-files) (ssh-files)))
   (simple-service 'sem-agent-accounts home-activation-service-type
                   (accounts-activation))
   (simple-service 'sem-ssh-config home-activation-service-type
                   (ssh-config-activation))
   ;; The passphrase prompt is pinentry-gnome3 with libsecret: tick
   ;; "Save in password manager" once and the passphrase is kept in the
   ;; Secret Service, i.e. in KeePassXC; later signatures need no prompt
   ;; while the database is unlocked.  KeePassXC is the SSH agent, so no
   ;; ssh-support here.
   (service home-gpg-agent-service-type
            (home-gpg-agent-configuration
             (gnupg gnupg)
             (pinentry-program
              (file-append pinentry-gnome3 "/bin/pinentry-gnome3"))))))

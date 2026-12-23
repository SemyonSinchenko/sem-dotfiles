;;; sem-secrets-tests.el --- ERT for sem-secrets.el on a fake registry  -*- lexical-binding: t; -*-
;; Run: tests/sem-secrets/run.sh.  No real secrets: keepassxc-cli and gh are
;; stubs that log their calls; ssh-keygen is real (temporary key).

(require 'ert)
(require 'sem-secrets)

(defvar secrets-test-ss-calls nil
  "Calls of the stub Secret Service writer: (VAULT VALUE-LENGTH).")

(defconst secrets-test-dir (file-name-directory (or load-file-name buffer-file-name)))

(defconst secrets-test-registry "\
;;; fake registry (this comment must survive)
(secret FAKE_API_KEY
  :kind env
  :vault \"AI/fake/FAKE_API_KEY\"
  :consumers (emacs-desktop run-claude)
  :rotate-every 30
  :rotated \"2026-01-01\"
  :status live)

;; alias
(secret FAKE_KEY :kind env :status alias :alias-of FAKE_API_KEY :consumers (project:x))

(secret old-ssh
  :kind ssh-auth
  :vault \"Dev/old-ssh\"
  :registered-at ((github-account-key \"main\" 4242)
                  (authorized-keys \"vps.example\"))
  :consumers (git:github)
  :rotate-every 365
  :status live)

(secret dead :kind env :vault \"X/old/dead\" :rotate-every 10 :rotated \"2020-01-01\" :status revoke)

(secret GH_TOKEN
  :kind env
  :vault \"Dev/GitHub/GH_TOKEN\"
  :consumers (run-claude)
  :rotate-every 90
  :expires \"2026-02-10\"
  :rotated \"2025-12-20\"
  :status live)

(secret gpg-key :kind gpg :vault \"Dev/gpg\" :expires \"2029-08-24\" :status live)

(secret STUB_TOKEN
  :kind env
  :vault \"Dev/GitHub/STUB_TOKEN\"
  :consumers (github-ro-mcp)
  :rotate-every 90
  :rotated unknown
  :status eval)
")

(defmacro secrets-test-with-repo (&rest body)
  "Temporary repository with a fake registry and stubs."
  (declare (indent 0))
  `(let* ((repo (make-temp-file "secrets-test-repo-" t))
          (log (expand-file-name "calls.log" repo))
          (sem-secrets-repo repo)
          (sem-secrets-keepassxc-database (expand-file-name "test.kdbx" repo))
          (sem-secrets-keepassxc-cli (expand-file-name "fake-keepassxc-cli" secrets-test-dir))
          (sem-secrets-gh (expand-file-name "fake-gh" secrets-test-dir))
          (sem-secrets-db-password-function (lambda () (copy-sequence "db-pass")))
          (sem-secrets-expiry-lead-days 14)
          (sem-secrets-store-backend 'secret-service)
          (secrets-test-ss-calls nil)
          (sem-secrets-secret-service-store-function
           (lambda (vault value)
             ;; record the length only: the value must not leak into logs
             (push (list vault (length value)) secrets-test-ss-calls)))
          (sem-secrets-secret-service-update-function
           (lambda (vault value)
             (push (list 'update vault (length value)) secrets-test-ss-calls)))
          (process-environment (cons (concat "SEM_SECRETS_TEST_LOG=" log) process-environment)))
     (make-directory (expand-file-name "secrets" repo))
     (with-temp-file (expand-file-name "secrets/registry.sexp" repo)
       (insert secrets-test-registry))
     (unwind-protect (progn ,@body)
       (delete-directory repo t))))

(defun secrets-test-file (repo rel)
  (with-temp-buffer (insert-file-contents (expand-file-name rel repo)) (buffer-string)))
(defun secrets-test-log (repo) (if (file-exists-p (expand-file-name "calls.log" repo))
                         (secrets-test-file repo "calls.log") ""))

;;; reading

(ert-deftest secrets-test-read-only-read ()
  "The registry is read via read; the package never loads/evals it."
  (secrets-test-with-repo
    (let ((forms (sem-secrets-read-registry)))
      (should (= 7 (length forms)))
      (should (equal '(emacs-desktop run-claude)
                     (sem-secrets--get (car forms) :consumers)))))
  (let ((src (with-temp-buffer
               (insert-file-contents (locate-library "sem-secrets.el"))
               (buffer-string))))
    (should-not (string-match-p "(\\(load\\|eval\\|load-file\\|eval-buffer\\) " src))))

(ert-deftest secrets-test-code-in-registry-not-executed ()
  "A \"code\" form in the registry is rejected, not executed."
  (secrets-test-with-repo
    (with-temp-file (expand-file-name "secrets/registry.sexp" repo)
      (insert "(setq secrets-test-pwned t)\n"))
    (defvar secrets-test-pwned nil)
    (should-error (sem-secrets-read-registry))
    (should-not secrets-test-pwned)))

;;; rotation.org

(ert-deftest secrets-test-rotation-org ()
  (secrets-test-with-repo
    (let ((org (sem-secrets-rotation-org)))
      ;; 2026-01-01 + 30
      (should (string-match-p "TODO Rotate FAKE_API_KEY" org))
      (should (string-match-p "SCHEDULED: <2026-01-31 " org))
      ;; date unknown -> today
      (should (string-match-p
               (concat "Rotate old-ssh[^\n]*\n  SCHEDULED: <"
                       (format-time-string "%Y-%m-%d"))
               org))
      ;; alias and revoked get no tasks; no repeaters (+1m)
      (should-not (string-match-p "Rotate \\(FAKE_KEY\\|dead\\) " org))
      (should-not (string-match-p "<[^>]*\\+[0-9]" org)))))

(ert-deftest secrets-test-rotation-org-expiry ()
  "Due = min(rotated + every, expires - lead); expires alone also makes a task."
  (secrets-test-with-repo
    (let ((org (sem-secrets-rotation-org)))
      ;; for GH_TOKEN, rotation 2025-12-20 + 90 = 2026-03-20, expiry 2026-02-10 - 14 = 2026-01-27
      (should (string-match-p
               "TODO Rotate GH_TOKEN (expires 2026-02-10)[^\n]*\n  SCHEDULED: <2026-01-27 [^>]*> DEADLINE: <2026-02-10 "
               org))
      ;; gpg: no :rotate-every, only :expires
      (should (string-match-p "Rotate gpg-key (expires 2029-08-24)[^\n]*\n  SCHEDULED: <2029-08-10 " org))
      ;; no expiry -> no DEADLINE
      (should (string-match-p "Rotate FAKE_API_KEY :secret:env:\n  SCHEDULED: <2026-01-31 [A-Za-z]+>\n" org)))
    (let ((sem-secrets-expiry-lead-days 0))
      (should (equal "2026-02-10"
                     (format-time-string "%Y-%m-%d" (sem-secrets--due (sem-secrets--find 'GH_TOKEN))))))))

(ert-deftest secrets-test-mark-rotated-new-expiry ()
  (secrets-test-with-repo
    (sem-secrets-mark-rotated 'GH_TOKEN "2026-02-01" "2026-05-02")
    (let ((f (sem-secrets--find 'GH_TOKEN)))
      (should (equal "2026-05-02" (sem-secrets--get f :expires)))
      ;; min(2026-02-01 + 90 = 2026-05-02, 2026-05-02 - 14 = 2026-04-18)
      (should (equal "2026-04-18" (format-time-string "%Y-%m-%d" (sem-secrets--due f)))))
    ;; interactive: the new expiry is asked only for secrets with :expires
    (cl-letf (((symbol-function 'read-string) (lambda (&rest _) "")))
      (should-not (sem-secrets--read-new-expiry 'GH_TOKEN))
      (should-not (sem-secrets--read-new-expiry 'FAKE_API_KEY)))
    (cl-letf (((symbol-function 'read-string) (lambda (&rest _) (error "asked"))))
      (should-not (sem-secrets--read-new-expiry 'FAKE_API_KEY)))))

(ert-deftest secrets-test-command-map ()
  (should (keymapp sem-secrets-command-map))
  (should (eq (keymap-lookup sem-secrets-command-map "a") #'sem-secrets-register))
  (should (eq (keymap-lookup sem-secrets-command-map "r") #'sem-secrets-rotate))
  (should (eq (keymap-lookup sem-secrets-command-map "w") #'sem-secrets-where))
  (should (eq (keymap-lookup sem-secrets-command-map "m") #'sem-secrets-mark-rotated)))

(ert-deftest secrets-test-mark-rotated-preserves-text ()
  (secrets-test-with-repo
    (sem-secrets-mark-rotated 'FAKE_API_KEY "2026-12-15")
    (let ((text (secrets-test-file repo "secrets/registry.sexp")))
      (should (string-match-p ":rotated \"2026-12-15\"" text))
      (should-not (string-match-p "2026-01-01" text))
      (should (string-match-p "^;;; fake registry" text))
      (should (string-match-p "^;; alias" text)))
    ;; old-ssh had no :rotated -- inserted before :status
    (sem-secrets-mark-rotated 'old-ssh "2026-12-15")
    (should (equal "2026-12-15"
                   (sem-secrets--get (sem-secrets--find 'old-ssh) :rotated)))
    (should (eq 'live (sem-secrets--get (sem-secrets--find 'old-ssh) :status)))
    (should (string-match-p "SCHEDULED: <2027-01-14 "
                            (secrets-test-file repo "secrets/rotation.org")))))

(ert-deftest secrets-test-done-in-org-updates-registry ()
  "DONE on a task in rotation.org -> :rotated in registry -> task moved."
  (secrets-test-with-repo
    (sem-secrets-generate-rotation)
    (sem-secrets-org-mode 1)
    (unwind-protect
        (with-current-buffer (find-file-noselect (sem-secrets--rotation-file))
          (goto-char (point-min))
          (re-search-forward "Rotate FAKE_API_KEY")
          (org-todo "DONE")
          ;; mark-rotated is deferred via run-at-time 0
          (let ((deadline (+ (float-time) 5)))
            (while (and (< (float-time) deadline)
                        (not (sem-secrets--get (sem-secrets--find 'FAKE_API_KEY) :rotated))
                        (equal "2026-01-01"
                               (sem-secrets--get (sem-secrets--find 'FAKE_API_KEY) :rotated)))
              (accept-process-output nil 0.05)))
          (accept-process-output nil 0.2)
          (should (equal (format-time-string "%Y-%m-%d")
                         (sem-secrets--get (sem-secrets--find 'FAKE_API_KEY) :rotated)))
          (should (string-match-p
                   (concat "TODO Rotate FAKE_API_KEY[^\n]*\n  SCHEDULED: <"
                           (format-time-string "%Y-%m-%d" (time-add nil (days-to-time 30))))
                   (buffer-string)))
          (kill-buffer))
      (sem-secrets-org-mode -1))))

;;; registration

(ert-deftest secrets-test-register-env ()
  "Default backend: the value goes to the Secret Service writer, not to keepassxc-cli."
  (secrets-test-with-repo
    (cl-letf (((symbol-function 'read-passwd) (lambda (&rest _) (copy-sequence "s3cr3t-value"))))
      (sem-secrets-register 'NEW_KEY 'env "AI/new/NEW_KEY" '(emacs-desktop) 60))
    (let ((f (sem-secrets--find 'NEW_KEY)))
      (should (eq 'env (sem-secrets--get f :kind)))
      (should (equal "AI/new/NEW_KEY" (sem-secrets--get f :vault)))
      (should (eq 60 (sem-secrets--get f :rotate-every)))
      (should-not (plist-member (cddr f) :expires))
      (should (eq 'live (sem-secrets--get f :status))))
    (should (equal '(("AI/new/NEW_KEY" 12)) secrets-test-ss-calls))
    ;; no database password asked, keepassxc-cli not called
    (should (equal "" (secrets-test-log repo)))
    (should-not (string-match-p "s3cr3t" (secrets-test-file repo "secrets/registry.sexp")))
    (should (string-match-p "NEW_KEY" (secrets-test-file repo "secrets/rotation.org")))))

(ert-deftest secrets-test-register-env-keepassxc-cli ()
  "Fallback backend: keepassxc-cli gets the full path from the root, values via stdin."
  (secrets-test-with-repo
    (let ((sem-secrets-store-backend 'keepassxc-cli))
      (cl-letf (((symbol-function 'read-passwd) (lambda (&rest _) (copy-sequence "s3cr3t-value"))))
        (sem-secrets-register 'NEW_KEY 'env "AI/new/NEW_KEY" '(emacs-desktop) 60)))
    (should-not secrets-test-ss-calls)
    (should (string-match-p
             "^keepassxc-cli add -q -p .*test.kdbx Secret-Service-Integration/AI/new/NEW_KEY stdin-lines=2$"
             (secrets-test-log repo)))
    (should-not (string-match-p "s3cr3t" (secrets-test-log repo)))
    (should-not (string-match-p "s3cr3t" (secrets-test-file repo "secrets/registry.sexp")))))

(ert-deftest secrets-test-register-file-not-exposed ()
  "A file entry outside the Secret Service group always goes through keepassxc-cli."
  (secrets-test-with-repo
    (cl-letf (((symbol-function 'read-passwd) (lambda (&rest _) (copy-sequence "tok"))))
      (sem-secrets-register 'maven-token 'file "OSS/Maven/x/central-token" '(publish:maven:x)
                            90 nil nil))
    (should-not secrets-test-ss-calls)
    (should (string-match-p "^keepassxc-cli add -q -p .*test.kdbx OSS/Maven/x/central-token stdin-lines=2$"
                            (secrets-test-log repo)))
    ;; and exposed: Secret Service
    (cl-letf (((symbol-function 'read-passwd) (lambda (&rest _) (copy-sequence "tok"))))
      (sem-secrets-register 'app-login 'file "Personal/app-login" '(emacs-desktop) nil nil t))
    (should (equal '(("Personal/app-login" 3)) secrets-test-ss-calls))
    (should-not (plist-member (cddr (sem-secrets--find 'app-login)) :rotate-every))))

(ert-deftest secrets-test-register-with-expiry ()
  "A token with a provider expiry: :expires is recorded and drives the due date."
  (secrets-test-with-repo
    (cl-letf (((symbol-function 'read-passwd) (lambda (&rest _) (copy-sequence "ghp_x")))
              ((symbol-function 'format-time-string)
               (let ((orig (symbol-function 'format-time-string)))
                 (lambda (fmt &optional time zone)
                   (funcall orig fmt (or time (sem-secrets--date "2026-12-01")) zone)))))
      (sem-secrets-register 'GH_RO 'env "Dev/GitHub/GH_RO" '(run-claude) 90 "2027-01-30")
      (let ((f (sem-secrets--find 'GH_RO)))
        (should (equal "2027-01-30" (sem-secrets--get f :expires)))
        (should (equal "2026-12-01" (sem-secrets--get f :rotated)))
        ;; min(2026-12-01 + 90 = 2027-03-01, 2027-01-30 - 14 = 2027-01-16)
        (should (equal "2027-01-16" (format-time-string "%Y-%m-%d" (sem-secrets--due f))))))
    (should-error (sem-secrets-register 'BAD 'env "Dev/BAD" nil 90 "30.01.2027")
                  :type 'user-error)
    (should-error (sem-secrets-register 'BAD 'env "Dev/BAD" nil -5)
                  :type 'user-error)
    (should-not (sem-secrets--find 'BAD))))

(ert-deftest secrets-test-register-store-failure-leaves-registry ()
  "If storing the value fails, the registry is not touched."
  (secrets-test-with-repo
    (let ((before (secrets-test-file repo "secrets/registry.sexp"))
          (sem-secrets-secret-service-store-function
           (lambda (&rest _) (user-error "KeePassXC already has an entry"))))
      (cl-letf (((symbol-function 'read-passwd) (lambda (&rest _) (copy-sequence "v"))))
        (should-error (sem-secrets-register 'NEW_KEY 'env "AI/new/NEW_KEY" '(x) 60)
                      :type 'user-error))
      (should (equal before (secrets-test-file repo "secrets/registry.sexp"))))))

(ert-deftest secrets-test-value-cleared ()
  "The value read by read-passwd is wiped after it is stored."
  (secrets-test-with-repo
    (let ((value (copy-sequence "s3cr3t")))
      (cl-letf (((symbol-function 'read-passwd) (lambda (&rest _) value)))
        (sem-secrets-register 'NEW_KEY 'env "AI/new/NEW_KEY" '(x) 60))
      (should-not (string-match-p "s3cr3t" value)))))

(ert-deftest secrets-test-groups-completion ()
  (secrets-test-with-repo
    (let ((groups (sem-secrets--all-groups)))
      (should (member "AI" groups))
      (should (member "AI/fake" groups))
      (should (member "Dev/GitHub" groups))
      (should-not (member "AI/fake/FAKE_API_KEY" groups)))))

(ert-deftest secrets-test-interactive-register ()
  "The interactive flow: env title = name, group from completion."
  (secrets-test-with-repo
    (let ((answers (list "AI/newco"     ; group
                         "emacs-desktop" "" ; consumers
                         )))
      (cl-letf (((symbol-function 'read-string)
                 (lambda (prompt &rest _)
                   (cond ((string-prefix-p "Secret name" prompt) "NEWCO_API_KEY")
                         ((string-prefix-p "Expires" prompt) "2027-06-01")
                         (t (error "unexpected prompt %s" prompt)))))
                ((symbol-function 'completing-read)
                 (lambda (prompt &rest _)
                   (if (string-prefix-p "Kind" prompt) "env" (pop answers))))
                ((symbol-function 'read-number) (lambda (&rest _) 0))
                ((symbol-function 'read-passwd) (lambda (&rest _) (copy-sequence "v"))))
        (call-interactively #'sem-secrets-register)))
    (let ((f (sem-secrets--find 'NEWCO_API_KEY)))
      (should (equal "AI/newco/NEWCO_API_KEY" (sem-secrets--get f :vault)))
      (should (equal '(emacs-desktop) (sem-secrets--get f :consumers)))
      (should-not (plist-member (cddr f) :rotate-every))
      (should (equal "2027-06-01" (sem-secrets--get f :expires))))
    (should (equal '(("AI/newco/NEWCO_API_KEY" 1)) secrets-test-ss-calls))))

(ert-deftest secrets-test-register-rejects-spaces-in-vault ()
  (secrets-test-with-repo
    (should-error (sem-secrets-register 'SPACED 'env "AI/Some key" '(emacs-desktop) 60)
                  :type 'user-error)
    (should-error (sem-secrets-register 'SPACED 'env "no-group" '(emacs-desktop) 60)
                  :type 'user-error)
    (should-not (sem-secrets--find 'SPACED))
    (should-error (sem-secrets-register 'SPACED 'env "AI/DeepSeek" '(emacs-desktop) 60)
                  :type 'user-error)
    (should-error (sem-secrets-register 'SPACED 'env "AI/spaced/OTHER" '(emacs-desktop) 60)
                  :type 'user-error)
    (should (sem-secrets--vault-path-p "Infra/Nextcloud/desktop-app-password"))
    (should (sem-secrets--vault-path-p "Infra/AWS/sem-admin/AWS_ACCESS_KEY_ID"))))

(ert-deftest secrets-test-register-ssh ()
  (secrets-test-with-repo
    (sem-secrets-register 'new-ssh 'ssh-auth "Dev/new-ssh" '(git:github) 365)
    (let* ((f (sem-secrets--find 'new-ssh))
           (pub (sem-secrets--get f :public)))
      (should (equal "secrets/ssh/new-ssh.pub" pub))
      (should (string-prefix-p "ssh-ed25519 " (secrets-test-file repo pub)))
      (should (string-prefix-p "SHA256:" (sem-secrets--get f :public-fingerprint))))
    (let ((log (secrets-test-log repo)))
      (should (string-match-p "attachment-import -q .* Dev/new-ssh id_ed25519 " log))
      (should (string-match-p "attachment-import -q .* Dev/new-ssh KeeAgent.settings " log))
      ;; the private part went to keepassxc-cli and nowhere else
      (should (string-match-p "imported-private-key=yes" log)))
    ;; the temp directory is wiped; no private key in the repo
    (should-not (directory-files temporary-file-directory nil "\\`sem-secrets-"))
    (should-not (cl-some (lambda (f) (string-match-p "PRIVATE KEY"
                                                     (secrets-test-file repo f)))
                         (directory-files-recursively repo "" nil)
                         ))))

;;; rotation

(ert-deftest secrets-test-rotate-ssh-with-gh ()
  (secrets-test-with-repo
    (let ((text (sem-secrets-rotate 'old-ssh (lambda (_) t))))
      (should (string-match-p "\\[X\\] GitHub: new account key" text))
      (should (string-match-p "\\[ \\] vps.example: add secrets/ssh/old-ssh.pub" text))
      (should (string-match-p "\\[X\\] old key revoked" text)))
    (let ((log (secrets-test-log repo)))
      (should (string-match-p "^keepassxc-cli edit -q .* Dev/old-ssh -t old-ssh-old-" log))
      (should (string-match-p "^gh ssh-key add .*/secrets/ssh/old-ssh.pub --title old-ssh$" log))
      (should (string-match-p "^gh ssh-key delete 4242 --yes$" log))
      ;; the new key is added before the old one is revoked
      (should (< (string-match "gh ssh-key add" log) (string-match "gh ssh-key delete" log))))
    (let ((f (sem-secrets--find 'old-ssh)))
      (should (equal (format-time-string "%Y-%m-%d") (sem-secrets--get f :rotated)))
      (should (equal "secrets/ssh/old-ssh.pub" (sem-secrets--get f :public))))))

(ert-deftest secrets-test-rotate-no-revoke-without-confirm ()
  (secrets-test-with-repo
    (let ((text (sem-secrets-rotate 'old-ssh (lambda (_) nil))))
      (should (string-match-p "\\[ \\] revoke the old key" text)))
    (should-not (string-match-p "ssh-key delete" (secrets-test-log repo)))))

(ert-deftest secrets-test-rotate-env-checklist ()
  (secrets-test-with-repo
    (let ((text (sem-secrets-rotate 'FAKE_API_KEY)))
      (should (string-match-p "consumers (emacs-desktop run-claude)" text)))
    (should (equal "" (secrets-test-log repo)))))

(ert-deftest secrets-test-where ()
  (secrets-test-with-repo
    (let ((text (sem-secrets-where 'old-ssh)))
      (should (string-match-p "git:github" text))
      (should (string-match-p "authorized-keys" text)))))

;;; Secret Service over D-Bus (a throwaway gnome-keyring, see run.sh)

;; KeePassXC returns "/" from SearchItems for an entry in a group created
;; after the database was unlocked; no Item method may be called on "/".
(ert-deftest secrets-test-ss-unexposed-entry ()
  (require 'secrets)
  (let ((calls '()))
    (cl-letf (((symbol-function 'dbus-call-method)
               (lambda (_bus _service path _interface method &rest _args)
                 (push (cons method path) calls)
                 (pcase method
                   ("SearchItems" '("/"))
                   ("CreateItem" '("/" "/"))
                   (_ (error "unexpected D-Bus call %s on %s" method path))))))
      (let ((err (should-error (sem-secrets--ss-find "/coll" "/Dev/GitHub/X")
                               :type 'user-error)))
        (should (string-match-p "locked and unlocked" (cadr err)))
        (should (string-match-p "NOT stored" (cadr err))))
      ;; the create path stops at the lookup, before SetSecret
      (cl-letf (((symbol-function 'secrets-prompt) #'ignore))
        (should-error (sem-secrets--ss-create "/coll" "Dev/GitHub/X" "/Dev/GitHub/X"
                                              (copy-sequence "fake-value"))
                      :type 'user-error))
      (should-not (assoc "SetSecret" calls)))))

(ert-deftest secrets-test-ss-store-dbus ()
  "The real writer against a Secret Service: entry found by Path and label.
gnome-keyring keeps Path as a plain attribute; the KeePassXC-specific
part (groups from Path) is not covered here."
  (unless (getenv "SEM_SECRETS_TEST_DBUS")
    (ert-skip "set SEM_SECRETS_TEST_DBUS (run.sh starts gnome-keyring)"))
  (require 'secrets)
  (let ((value (copy-sequence "val-123")))
    (should (sem-secrets--ss-store "AI/x/TEST_KEY" value))
    (should (equal "val-123" value)))   ; the caller clears its own copy
  (should (equal "val-123" (secrets-get-secret "default" "TEST_KEY")))
  (should (equal "/AI/x/TEST_KEY" (secrets-get-attribute "default" "TEST_KEY" :Path)))
  ;; a second entry at the same path is refused
  (should-error (sem-secrets--ss-store "AI/x/TEST_KEY" (copy-sequence "other"))
                :type 'user-error)
  (should (equal "val-123" (secrets-get-secret "default" "TEST_KEY")))
  ;; replace: the same entry gets the new value (C-c x u)
  (should (sem-secrets--ss-store "AI/x/TEST_KEY" (copy-sequence "val-456") t))
  (should (equal "val-456" (secrets-get-secret "default" "TEST_KEY")))
  (should (= 1 (length (secrets-search-items "default" :Path "/AI/x/TEST_KEY"))))
  ;; replace creates a missing entry (a stub's first value)
  (should (sem-secrets--ss-store "AI/y/OTHER_KEY" (copy-sequence "v1") t))
  (should (equal "v1" (secrets-get-secret "default" "OTHER_KEY"))))

;;; update and dashboard

(ert-deftest secrets-test-update-stub-becomes-live ()
  "Updating a stub stores the value, sets :rotated/:expires, makes it live."
  (secrets-test-with-repo
    (let ((value (copy-sequence "ghp-new-value")))
      (sem-secrets-update 'STUB_TOKEN value "2027-03-23")
      (should-not (string-match-p "ghp" value)))  ; cleared
    (let ((f (sem-secrets--find 'STUB_TOKEN)))
      (should (eq 'live (sem-secrets--get f :status)))
      (should (equal (format-time-string "%Y-%m-%d") (sem-secrets--get f :rotated)))
      (should (equal "2027-03-23" (sem-secrets--get f :expires))))
    (should (equal '((update "Dev/GitHub/STUB_TOKEN" 13)) secrets-test-ss-calls))
    (should-not (string-match-p "ghp-new" (secrets-test-file repo "secrets/registry.sexp")))
    (should (string-match-p "STUB_TOKEN" (secrets-test-file repo "secrets/rotation.org")))
    ;; the comment of the fake registry survives the edit
    (should (string-match-p "this comment must survive"
                            (secrets-test-file repo "secrets/registry.sexp")))))

(ert-deftest secrets-test-update-keeps-expiry ()
  "Without a new expiry, :expires stays; a live secret stays live."
  (secrets-test-with-repo
    (sem-secrets-update 'GH_TOKEN (copy-sequence "x"))
    (let ((f (sem-secrets--find 'GH_TOKEN)))
      (should (equal "2026-02-10" (sem-secrets--get f :expires)))
      (should (eq 'live (sem-secrets--get f :status))))))

(ert-deftest secrets-test-update-refuses ()
  "SSH keys, aliases and revoked secrets are not updated here."
  (secrets-test-with-repo
    (dolist (name '(old-ssh FAKE_KEY dead))
      (should-error (sem-secrets-update name (copy-sequence "x"))
                    :type 'user-error))
    (should-error (sem-secrets-update 'GH_TOKEN (copy-sequence "x") "soon")
                  :type 'user-error)
    (should-not secrets-test-ss-calls)))

(ert-deftest secrets-test-update-keepassxc-cli ()
  "The keepassxc-cli backend edits the entry inside the exposed group."
  (secrets-test-with-repo
    (let ((sem-secrets-store-backend 'keepassxc-cli))
      (sem-secrets-update 'FAKE_API_KEY (copy-sequence "v")))
    (should (string-match-p
             "keepassxc-cli edit -q -p .*test.kdbx Secret-Service-Integration/AI/fake/FAKE_API_KEY stdin-lines=2"
             (secrets-test-log repo)))))

(ert-deftest secrets-test-update-interactive-candidates ()
  "The picker offers env/file secrets with a vault, not ssh/alias/revoked."
  (secrets-test-with-repo
    (let (offered)
      (cl-letf (((symbol-function 'completing-read)
                 (lambda (_p coll &rest _) (setq offered coll) "STUB_TOKEN"))
                ((symbol-function 'read-string) (lambda (&rest _) ""))
                ((symbol-function 'read-passwd)
                 (lambda (&rest _) (copy-sequence "v"))))
        (call-interactively #'sem-secrets-update))
      (should (equal (sort offered #'string<)
                     '("FAKE_API_KEY" "GH_TOKEN" "STUB_TOKEN")))
      (should (eq 'live (sem-secrets--get (sem-secrets--find 'STUB_TOKEN)
                                          :status))))))

(ert-deftest secrets-test-dashboard ()
  "The dashboard lists secrets by due date, undated last, no aliases."
  (secrets-test-with-repo
    (let ((rows (sem-secrets--dashboard-entries)))
      (should-not (assq 'FAKE_KEY rows))
      (let ((ids (mapcar #'car rows)))
        ;; GH_TOKEN is due 2026-01-27 (expiry minus 14 days), FAKE_API_KEY
        ;; 2026-01-31; the stub and the dead key have no due date
        (should (equal (seq-take ids 2) '(GH_TOKEN FAKE_API_KEY)))
        (should (equal "2026-02-10" (substring-no-properties
                                     (aref (cadr (assq 'GH_TOKEN rows)) 5))))
        (should (equal "-" (aref (cadr (assq 'STUB_TOKEN rows)) 6)))))
    (save-window-excursion (sem-secrets-dashboard))
    (with-current-buffer "*secrets*"
      (should (eq major-mode 'sem-secrets-dashboard-mode))
      (should (> (count-lines (point-min) (point-max)) 3))
      (kill-buffer))))

(ert-deftest secrets-test-command-map-update-dashboard ()
  (should (eq (keymap-lookup sem-secrets-command-map "u") #'sem-secrets-update))
  (should (eq (keymap-lookup sem-secrets-command-map "d") #'sem-secrets-dashboard)))

;;; value-hashes.tsv

(ert-deftest secrets-test-fingerprint-vectors ()
  "Same vectors as bin/sem-kdbx-check (tests/kdbx-check)."
  (let ((file (expand-file-name "../value-hashes/vectors.tsv" secrets-test-dir))
        (n 0))
    (with-temp-buffer
      (insert-file-contents file)
      (dolist (line (cdr (seq-remove (lambda (l) (or (string-empty-p l)
                                                     (string-prefix-p "#" l)))
                                     (split-string (buffer-string) "\n"))))
        (pcase-let ((`(,v ,len ,hex) (split-string line "\t")))
          (should (equal (sem-secrets-value-fingerprint
                          (json-parse-string (concat "\"" v "\"")))
                         (cons (string-to-number len) hex)))
          (setq n (1+ n)))))
    (should (> n 3))))

(ert-deftest secrets-test-update-records-hash ()
  "An env update rewrites its line in value-hashes.tsv, sorted, header kept."
  (secrets-test-with-repo
    (with-temp-file (expand-file-name "secrets/value-hashes.tsv" repo)
      (insert "name\tset\tlength\tsha256_12\nAAA\tyes\t3\t000000000000\n"
              "GH_TOKEN\tyes\t5\t111111111111\nZZZ\tyes\t1\t222222222222\n"))
    (sem-secrets-update 'GH_TOKEN (copy-sequence "fake-value"))
    (sem-secrets-update 'STUB_TOKEN (copy-sequence "a"))
    (should (equal (secrets-test-file repo "secrets/value-hashes.tsv")
                   (concat "name\tset\tlength\tsha256_12\n"
                           "AAA\tyes\t3\t000000000000\n"
                           "GH_TOKEN\tyes\t10\teb3d36d19065\n"
                           "STUB_TOKEN\tyes\t1\tca978112ca1b\n"
                           "ZZZ\tyes\t1\t222222222222\n")))))

;;; sem-secrets-tests.el ends here

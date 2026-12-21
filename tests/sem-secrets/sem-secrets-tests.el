;;; sem-secrets-tests.el --- ERT for sem-secrets.el on a fake registry  -*- lexical-binding: t; -*-
;; Run: tests/sem-secrets/run.sh.  No real secrets: keepassxc-cli and gh are
;; stubs that log their calls; ssh-keygen is real (temporary key).

(require 'ert)
(require 'sem-secrets)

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
      (should (= 4 (length forms)))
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
      (should-not (string-match-p "FAKE_KEY\\|dead" org))
      (should-not (string-match-p "<[^>]*\\+[0-9]" org)))))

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
  (secrets-test-with-repo
    (cl-letf (((symbol-function 'read-passwd) (lambda (&rest _) (copy-sequence "s3cr3t-value"))))
      (sem-secrets-register 'NEW_KEY 'env "AI/new/NEW_KEY" '(emacs-desktop) 60))
    (let ((f (sem-secrets--find 'NEW_KEY)))
      (should (eq 'env (sem-secrets--get f :kind)))
      (should (equal "AI/new/NEW_KEY" (sem-secrets--get f :vault)))
      (should (eq 'live (sem-secrets--get f :status))))
    ;; the value went to keepassxc-cli via stdin, not to the registry or the argument log
    (should-not (string-match-p "s3cr3t" (secrets-test-file repo "secrets/registry.sexp")))
    (should (string-match-p "^keepassxc-cli add -q -p .*AI/new/NEW_KEY stdin-lines=2$" (secrets-test-log repo)))
    (should-not (string-match-p "s3cr3t" (secrets-test-log repo)))
    (should (string-match-p "NEW_KEY" (secrets-test-file repo "secrets/rotation.org")))))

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

;;; sem-secrets-tests.el ends here

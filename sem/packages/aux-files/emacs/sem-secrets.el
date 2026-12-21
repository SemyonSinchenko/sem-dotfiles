;;; sem-secrets.el --- Secret rotation as a routine  -*- lexical-binding: t; -*-

;; Version: 0.1
;; Package-Requires: ((emacs "30.1"))

;;; Commentary:
;;
;; The secret registry is secrets/registry.sexp (no values).  This package:
;; - reads the registry ONLY via `read' (never `load'/`eval');
;; - generates secrets/rotation.org: a TODO with SCHEDULED = :rotated +
;;   :rotate-every; no repeating tasks -- state lives only in the registry;
;; - DONE in rotation.org -> `sem-secrets-mark-rotated' updates :rotated in
;;   the registry (edits the form's text; comments and order are kept) ->
;;   rotation.org is regenerated and the task moves to its new due date;
;; - `sem-secrets-register': new form + KeePassXC entry; for SSH the key is
;;   created in a temporary directory, private part -> KeePassXC,
;;   .pub -> repo;
;; - `sem-secrets-rotate': new key -> register the public part via API
;;   (gh) -> checklist for the rest -> mark-rotated -> revoke the old key
;;   after confirmation;
;; - `sem-secrets-where': consumers and registration places.
;;
;; External programs (keepassxc-cli, ssh-keygen, gh) are called by the names
;; in the variables below; tests replace them with stubs.

;;; Code:

(require 'cl-lib)
(require 'subr-x)
(require 'org)

(defvar org-state)  ; dynamic, from `org-todo'

(defgroup sem-secrets nil "Secret registry." :group 'tools)

(defcustom sem-secrets-repo (expand-file-name "~/sysconfig")
  "Root of the sysconfig repository."
  :type 'directory)
(defcustom sem-secrets-keepassxc-database
  ;; Same path as %keepassxc-database in home/desktop.scm.
  (expand-file-name "~/Nextcloud/sem.kdbx")
  "KeePassXC database for `keepassxc-cli'."
  :type 'file)
(defcustom sem-secrets-keepassxc-cli "keepassxc-cli" "Program." :type 'string)
(defcustom sem-secrets-ssh-keygen "ssh-keygen" "Program." :type 'string)
(defcustom sem-secrets-gh "gh" "Program." :type 'string)
(defcustom sem-secrets-db-password-function
  (lambda () (read-passwd "KeePassXC database password: "))
  "Function of no arguments returning the database password (not stored)."
  :type 'function)

(defun sem-secrets--registry-file ()
  (expand-file-name "secrets/registry.sexp" sem-secrets-repo))
(defun sem-secrets--rotation-file ()
  (expand-file-name "secrets/rotation.org" sem-secrets-repo))

;;;; Reading (`read' only)

(defun sem-secrets-read-registry (&optional file)
  "List of (secret NAME . PLIST) forms from FILE.  `read' only."
  (with-temp-buffer
    (insert-file-contents (or file (sem-secrets--registry-file)))
    (goto-char (point-min))
    (let (forms)
      (condition-case nil
          (while t
            (let ((f (read (current-buffer))))
              (unless (and (consp f) (eq (car f) 'secret) (symbolp (cadr f)))
                (error "registry: not a secret form: %S" f))
              (push f forms)))
        (end-of-file nil))
      (nreverse forms))))

(defun sem-secrets--name (f) (cadr f))
(defun sem-secrets--get (f key) (plist-get (cddr f) key))
(defun sem-secrets--find (name &optional forms)
  (cl-find name (or forms (sem-secrets-read-registry))
           :key #'sem-secrets--name))

;;;; rotation.org

(defun sem-secrets--due (f)
  "Next rotation date (a time value), or nil if rotation is not set."
  (let ((every (sem-secrets--get f :rotate-every))
        (rotated (sem-secrets--get f :rotated)))
    (when (and (integerp every)
               (memq (sem-secrets--get f :status) '(live)))
      (if (stringp rotated)
          (time-add (date-to-time (concat rotated " 00:00:00"))
                    (days-to-time every))
        ;; date unknown -- rotate now
        (date-to-time (format-time-string "%Y-%m-%d 00:00:00"))))))

(defun sem-secrets-rotation-org (&optional forms)
  "Text of rotation.org built from FORMS."
  (concat
   "# secrets/rotation.org -- generated from registry.sexp, do not edit.\n"
   "# DONE on a task -> :rotated in the registry -> file regenerated.\n"
   "#+TODO: TODO | DONE\n\n"
   (mapconcat
    (lambda (f)
      (let ((due (sem-secrets--due f))
            (name (symbol-name (sem-secrets--name f)))
            (kind (symbol-name (sem-secrets--get f :kind))))
        (when due
          (format "* TODO Rotate %s :secret:%s:\n  SCHEDULED: <%s>\n  :PROPERTIES:\n  :SECRET:   %s\n  :END:\n"
                  name (replace-regexp-in-string "-" "_" kind)
                  (format-time-string "%Y-%m-%d %a" due) name))))
    (or forms (sem-secrets-read-registry))
    "")))

(defun sem-secrets-generate-rotation ()
  "Regenerate secrets/rotation.org."
  (interactive)
  (let ((file (sem-secrets--rotation-file))
        (text (sem-secrets-rotation-org)))
    (with-temp-file file (insert text))
    (when-let* ((buf (find-buffer-visiting file)))
      (with-current-buffer buf (revert-buffer t t t)))
    file))

;;;; Editing the registry as text (no eval)

(defun sem-secrets--goto-form (name)
  "Move to the start of the (secret NAME ...) form in the current buffer."
  (goto-char (point-min))
  (let ((re (format "^(secret[ \t\n]+%s[ \t\n)]" (regexp-quote (symbol-name name)))))
    (unless (re-search-forward re nil t)
      (error "Not in the registry: %s" name))
    (goto-char (match-beginning 0))))

(defun sem-secrets--set-prop (name key value)
  "In form NAME, set KEY to VALUE (inserted before :status if absent)."
  (sem-secrets--goto-form name)
  (let* ((start (point))
         (end (save-excursion (forward-sexp) (point)))
         (printed (prin1-to-string value)))
    (save-restriction
      (narrow-to-region start end)
      (goto-char (point-min))
      (if (re-search-forward (format "[ \t\n]%s[ \t\n]" (regexp-quote (symbol-name key))) nil t)
          (let ((vbeg (progn (skip-chars-forward " \t\n") (point)))
                (vend (progn (forward-sexp) (point))))
            (delete-region vbeg vend)
            (goto-char vbeg)
            (insert printed))
        (goto-char (point-max))
        (if (re-search-backward "[ \t\n]:status[ \t\n]" nil t)
            (progn (forward-char 1)
                   (insert (format "%s %s\n  " key printed)))
          (goto-char (1- (point-max)))
          (insert (format "\n  %s %s" key printed)))))))

(defun sem-secrets--edit-registry (fn)
  "Call FN in a buffer with the registry and save the file."
  (let ((file (sem-secrets--registry-file)))
    (with-temp-buffer
      (insert-file-contents file)
      (emacs-lisp-mode)
      (funcall fn)
      (write-region (point-min) (point-max) file nil 'silent))
    ;; check: the file is still readable
    (sem-secrets-read-registry)))

(defun sem-secrets-mark-rotated (name &optional date)
  "Set :rotated DATE (default today) for NAME and regenerate rotation.org."
  (interactive (list (sem-secrets--read-name "Rotated: ")))
  (let ((date (or date (format-time-string "%Y-%m-%d"))))
    (sem-secrets--edit-registry
     (lambda () (sem-secrets--set-prop name :rotated date)))
    (sem-secrets-generate-rotation)
    (message "sem-secrets: %s :rotated %s" name date)
    date))

(defun sem-secrets--after-todo-state-change ()
  "DONE on a task with :SECRET: -> mark-rotated (after org-todo returns)."
  (when (and (equal org-state "DONE")
             (org-entry-get nil "SECRET"))
    (let ((name (intern (org-entry-get nil "SECRET"))))
      ;; regeneration changes the buffer -- run it after org-todo finishes
      (run-at-time 0 nil #'sem-secrets-mark-rotated name))))

;;;###autoload
(define-minor-mode sem-secrets-org-mode
  "DONE in rotation.org updates the registry."
  :global t
  (if sem-secrets-org-mode
      (add-hook 'org-after-todo-state-change-hook #'sem-secrets--after-todo-state-change)
    (remove-hook 'org-after-todo-state-change-hook #'sem-secrets--after-todo-state-change)))

;;;; External programs

(defun sem-secrets--call (program stdin &rest args)
  "Run PROGRAM with ARGS and STDIN (a string or nil).
Signal an error on a non-zero exit code.  Return stdout."
  (with-temp-buffer
    (let* ((out (current-buffer))
           (code (if stdin
                     (with-temp-buffer
                       (insert stdin)
                       (apply #'call-process-region (point-min) (point-max)
                              program nil out nil args))
                   (apply #'call-process program nil out nil args))))
      (unless (eq code 0)
        (error "%s %s: exit code %s: %s" program (string-join args " ") code
               (string-trim (buffer-string))))
      (buffer-string))))

(defun sem-secrets--kp (db-pass &rest args)
  "Run keepassxc-cli ARGS; the database password goes via stdin."
  (apply #'sem-secrets--call sem-secrets-keepassxc-cli (concat db-pass "\n")
         (car args) "-q" (append (list sem-secrets-keepassxc-database) (cdr args))))

(defun sem-secrets--keeagent-settings (attachment)
  (format "<?xml version=\"1.0\" encoding=\"UTF-8\"?>
<EntrySettings xmlns:xsd=\"http://www.w3.org/2001/XMLSchema\" xmlns:xsi=\"http://www.w3.org/2001/XMLSchema-instance\">
  <AllowUseOfSshKey>true</AllowUseOfSshKey>
  <AddAtDatabaseOpen>true</AddAtDatabaseOpen>
  <RemoveAtDatabaseClose>true</RemoveAtDatabaseClose>
  <UseConfirmConstraintWhenAdding>true</UseConfirmConstraintWhenAdding>
  <UseLifetimeConstraintWhenAdding>false</UseLifetimeConstraintWhenAdding>
  <LifetimeConstraintDuration>600</LifetimeConstraintDuration>
  <Location>
    <SelectedType>attachment</SelectedType>
    <AttachmentName>%s</AttachmentName>
    <SaveAttachmentToTempFile>false</SaveAttachmentToTempFile>
    <FileName />
  </Location>
</EntrySettings>
" attachment))

(defun sem-secrets--wipe-directory (dir)
  "Overwrite the files in DIR with zeros and delete the directory."
  (dolist (f (directory-files dir t "\\`[^.]"))
    (when (file-regular-p f)
      (let ((size (file-attribute-size (file-attributes f))))
        (with-temp-file f (insert (make-string size 0))))
      (delete-file f)))
  (delete-directory dir t))

(defun sem-secrets--new-ssh-key (name db-pass vault)
  "Create an ed25519 key in a temp directory -> KeePassXC (entry VAULT),
.pub -> repository.  Return (PUB-PATH-IN-REPO . FINGERPRINT)."
  (let ((tmp (make-temp-file "sem-secrets-" t)))
    (unwind-protect
        (let* ((key (expand-file-name "id_ed25519" tmp))
               (settings (expand-file-name "KeeAgent.settings" tmp))
               (pub-rel (format "secrets/ssh/%s.pub" name))
               (pub (expand-file-name pub-rel sem-secrets-repo)))
          (set-file-modes tmp #o700)
          (sem-secrets--call sem-secrets-ssh-keygen nil
                             "-q" "-t" "ed25519" "-N" "" "-C" (symbol-name name)
                             "-f" key)
          (with-temp-file settings (insert (sem-secrets--keeagent-settings "id_ed25519")))
          (sem-secrets--kp db-pass "add" vault)
          (sem-secrets--kp db-pass "attachment-import" vault "id_ed25519" key)
          (sem-secrets--kp db-pass "attachment-import" vault "KeeAgent.settings" settings)
          (make-directory (file-name-directory pub) t)
          (copy-file (concat key ".pub") pub t)
          (cons pub-rel
                (car (split-string
                      (cadr (split-string
                             (sem-secrets--call sem-secrets-ssh-keygen nil "-lf" pub)))))))
      (sem-secrets--wipe-directory tmp))))

;;;; Commands

(defun sem-secrets--read-name (prompt)
  (intern (completing-read prompt
                           (mapcar (lambda (f) (symbol-name (sem-secrets--name f)))
                                   (sem-secrets-read-registry))
                           nil t)))

(defun sem-secrets--all-consumers ()
  (delete-dups (mapcan (lambda (f) (copy-sequence (sem-secrets--get f :consumers)))
                       (sem-secrets-read-registry))))

;;;###autoload
(defun sem-secrets--vault-path-p (vault)
  "Non-nil if VAULT is a KeePassXC entry path \"Group/.../title\".
Groups are words joined by \"-\"; the title is lower case
\(\"desktop-app-password\") or an environment variable name."
  (let ((case-fold-search nil)
        (parts (split-string vault "/")))
    (and (>= (length parts) 2)
         (cl-every (lambda (part) (string-match-p "\\`[[:alnum:]._+-]+\\'" part))
                   (butlast parts))
         (string-match-p "\\`\\(?:[a-z0-9.-]+\\|[A-Z0-9_]+\\)\\'" (car (last parts))))))

(defun sem-secrets-register (name kind vault consumers &optional rotate-every)
  "Add secret NAME to the registry and KeePassXC.
Interactively: KIND, entry path VAULT in the database, CONSUMERS
\(completion from the registry; empty input ends the list).  env/file: the
value is read with `read-passwd' and passed to keepassxc-cli via stdin
\(never written to disk).  ssh-auth/ssh-sign: the key is generated in a
temporary directory."
  (interactive
   (let* ((name (intern (read-string "Secret name: ")))
          (kind (intern (completing-read "Kind: " '("env" "ssh-auth" "ssh-sign" "file") nil t)))
          (vault (read-string "KeePassXC entry (Group/lower-case-title): "))
          (all (mapcar #'symbol-name (sem-secrets--all-consumers)))
          (consumers (let (acc c)
                       (while (not (string-empty-p
                                    (setq c (completing-read "Consumer (RET to finish): " all))))
                         (push (intern c) acc))
                       (nreverse acc))))
     (list name kind vault consumers (read-number "Rotate every N days: " 90))))
  (when (sem-secrets--find name)
    (user-error "%s is already in the registry" name))
  (unless (sem-secrets--vault-path-p vault)
    (user-error "Entry path %S: use Group/title-in-lower-case or Group/ENV_NAME" vault))
  (when (and (eq kind 'env)
             (not (string-suffix-p (concat "/" (symbol-name name)) vault)))
    (user-error "Entry path %S: an env entry is titled with the variable name (Group/service/%s)"
                vault name))
  (let* ((db-pass (funcall sem-secrets-db-password-function))
         (extra
          (pcase kind
            ((or 'ssh-auth 'ssh-sign)
             (let ((pub (sem-secrets--new-ssh-key name db-pass vault)))
               (list :public (car pub) :public-fingerprint (cdr pub))))
            (_
             (let ((value (read-passwd (format "Value of %s: " name))))
               (unwind-protect
                   (sem-secrets--call sem-secrets-keepassxc-cli
                                      (concat db-pass "\n" value "\n")
                                      "add" "-q" "-p" sem-secrets-keepassxc-database vault)
                 (clear-string value)))
             nil)))
         (plist (append (list :kind kind :vault vault)
                        extra
                        (list :consumers consumers
                              :rotate-every (or rotate-every 90)
                              :rotated (format-time-string "%Y-%m-%d")
                              :status 'live))))
    (clear-string db-pass)
    (let ((file (sem-secrets--registry-file)))
      (with-temp-buffer
        (insert-file-contents file)
        (goto-char (point-max))
        (unless (bolp) (insert "\n"))
        (insert "\n(secret " (symbol-name name))
        (cl-loop for (k v) on plist by #'cddr
                 do (insert (format "\n  %s %s" k (prin1-to-string v))))
        (insert ")\n")
        (write-region (point-min) (point-max) file nil 'silent)))
    (sem-secrets-read-registry)
    (sem-secrets-generate-rotation)
    (message "sem-secrets: %s registered" name)
    name))

(defun sem-secrets--checklist-item (reg new-pub name)
  "Checklist line for registration place REG that has no API."
  (pcase reg
    (`(authorized-keys ,host)
     (format "- [ ] %s: add %s to authorized_keys, test login with the new key, remove the old one"
             host new-pub))
    (`(provider ,url)
     (format "- [ ] %s: issue a new key, save it in KeePassXC (%s), revoke the old one" url name))
    (`(server-env ,server ,var)
     (format "- [ ] %s: update %s in the server .env, make rollout" server var))
    (_ (format "- [ ] %S: update manually" reg))))

;;;###autoload
(defun sem-secrets-rotate (name &optional confirm-revoke)
  "Rotate NAME.  Return the checklist (a string) and display it.
SSH: new key (KeePassXC + .pub in the repo), register the public part on
GitHub via gh (account key, deploy key), checklist for the remaining
:registered-at places, mark-rotated, revoke the old key after confirmation
\(CONFIRM-REVOKE is a yes/no prompt function; default `y-or-n-p')."
  (interactive (list (sem-secrets--read-name "Rotate: ")))
  (let* ((f (or (sem-secrets--find name) (user-error "No such secret: %s" name)))
         (kind (sem-secrets--get f :kind))
         (vault (sem-secrets--get f :vault))
         (regs (sem-secrets--get f :registered-at))
         (confirm (or confirm-revoke #'y-or-n-p))
         (lines (list (format "* Rotation of %s (%s)" name (format-time-string "%Y-%m-%d"))))
         (revoke nil))
    (pcase kind
      ((or 'ssh-auth 'ssh-sign)
       (let* ((db-pass (funcall sem-secrets-db-password-function))
              (old-title (format "%s-old-%s" (file-name-nondirectory vault)
                                 (format-time-string "%Y-%m-%d"))))
         ;; the old entry stays under another title until revoked
         (sem-secrets--kp db-pass "edit" vault "-t" old-title)
         (let* ((pub (sem-secrets--new-ssh-key name db-pass vault))
                (pub-abs (expand-file-name (car pub) sem-secrets-repo)))
           (sem-secrets--edit-registry
            (lambda ()
              (sem-secrets--set-prop name :public (car pub))
              (sem-secrets--set-prop name :public-fingerprint (cdr pub))))
           (dolist (reg regs)
             (pcase reg
               (`(github-account-key ,_title ,old-id)
                (sem-secrets--call sem-secrets-gh nil "ssh-key" "add" pub-abs
                                   "--title" (symbol-name name))
                (push (format "- [X] GitHub: new account key added (gh ssh-key add)") lines)
                (push (lambda ()
                        (sem-secrets--call sem-secrets-gh nil "ssh-key" "delete"
                                           (format "%s" old-id) "--yes"))
                      revoke))
               (`(github-deploy-key ,repo ,old-id)
                (sem-secrets--call sem-secrets-gh nil "repo" "deploy-key" "add" pub-abs
                                   "-R" repo "-w" "-t" (symbol-name name))
                (push (format "- [X] GitHub %s: new deploy key (gh repo deploy-key add)" repo) lines)
                (push (lambda ()
                        (sem-secrets--call sem-secrets-gh nil "repo" "deploy-key" "delete"
                                           (format "%s" old-id) "-R" repo))
                      revoke))
               (_ (push (sem-secrets--checklist-item reg (car pub) name) lines))))
           (push (format "- [ ] KeePassXC: delete entry \"%s\" after verification" old-title) lines)
           (clear-string db-pass))))
      (_
       (dolist (reg regs) (push (sem-secrets--checklist-item reg nil vault) lines))
       (push (format "- [ ] consumers (%s): restart, verify"
                     (mapconcat #'prin1-to-string (sem-secrets--get f :consumers) " "))
             lines)))
    (sem-secrets-mark-rotated name)
    (push "- [X] :rotated updated, rotation.org regenerated" lines)
    (when revoke
      (if (funcall confirm "New key verified -- revoke the old one on GitHub? ")
          (progn (mapc #'funcall (nreverse revoke))
                 (push "- [X] old key revoked on GitHub" lines))
        (push "- [ ] revoke the old key on GitHub (gh ssh-key delete ...)" lines)))
    (let ((text (string-join (nreverse lines) "\n")))
      (when (called-interactively-p 'any)
        (with-current-buffer (get-buffer-create "*sem-secrets-rotate*")
          (erase-buffer) (insert text "\n") (org-mode)
          (display-buffer (current-buffer))))
      text)))

;;;###autoload
(defun sem-secrets-where (name)
  "Consumers and registration places of NAME."
  (interactive (list (sem-secrets--read-name "Where is it used: ")))
  (let* ((f (or (sem-secrets--find name) (user-error "No such secret: %s" name)))
         (text (format "%s [%s, %s]\n  consumers: %s\n  registered at: %s\n  copies: %s\n  rotated: %s, every %s days"
                       name (sem-secrets--get f :kind) (sem-secrets--get f :status)
                       (mapconcat #'prin1-to-string (sem-secrets--get f :consumers) " ")
                       (mapconcat #'prin1-to-string (sem-secrets--get f :registered-at) " ")
                       (or (sem-secrets--get f :copies) "—")
                       (or (sem-secrets--get f :rotated) "—")
                       (or (sem-secrets--get f :rotate-every) "—"))))
    (when (called-interactively-p 'any) (message "%s" text))
    text))

(provide 'sem-secrets)
;;; sem-secrets.el ends here

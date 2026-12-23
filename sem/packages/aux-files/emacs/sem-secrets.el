;;; sem-secrets.el --- Secret rotation as a routine  -*- lexical-binding: t; -*-

;; Version: 0.3.1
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
;; - `sem-secrets-register' (C-c x a): new form + KeePassXC entry.  env
;;   (and file entries that programs read) go to KeePassXC over the Secret
;;   Service, so the database stays open in the KeePassXC window and no
;;   database password is typed in Emacs; see "Secret Service backend".
;;   For SSH the key is created in a temporary directory, private part ->
;;   KeePassXC (keepassxc-cli), .pub -> repo;
;; - "TTL": :rotate-every (days since :rotated) and :expires (the date the
;;   provider invalidates the secret, e.g. a GitHub token); the task in
;;   rotation.org is due at whichever comes first, :expires minus
;;   `sem-secrets-expiry-lead-days';
;; - `sem-secrets-rotate': new key -> register the public part via API
;;   (gh) -> checklist for the rest -> mark-rotated -> revoke the old key
;;   after confirmation;
;; - `sem-secrets-where': consumers and registration places;
;; - `sem-secrets-command-map': the commands under one prefix (C-c x in
;;   the Emacs Desktop).
;;
;; External programs (keepassxc-cli, ssh-keygen, gh) are called by the names
;; in the variables below; tests replace them with stubs, and the Secret
;; Service writer `sem-secrets-secret-service-store-function' as well.

;;; Code:

(require 'cl-lib)
(require 'subr-x)
(require 'seq)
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
(defcustom sem-secrets-store-backend 'secret-service
  "How `sem-secrets-register' stores env values and program-readable files.
`secret-service': over D-Bus into the KeePassXC window that has the
database open (no database password in Emacs).  `keepassxc-cli': the
fallback; it opens the .kdbx file itself and asks for the database
password (do not use it while KeePassXC has unsaved changes in the
same file).  SSH keys and entries outside the Secret Service group
always use keepassxc-cli."
  :type '(choice (const secret-service) (const keepassxc-cli)))
(defcustom sem-secrets-secret-service-collection "default"
  "Secret Service collection (label or alias) of the KeePassXC database."
  :type 'string)
(defcustom sem-secrets-keepassxc-exposed-group "Secret-Service-Integration"
  "Group of the database exposed over the Secret Service, from the root.
Registry :vault paths of env secrets are relative to it; keepassxc-cli
needs the full path from the root."
  :type 'string)
(defcustom sem-secrets-expiry-lead-days 14
  "Days before :expires when the rotation task becomes due."
  :type 'natnum)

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

(defun sem-secrets--date-p (x)
  "Non-nil if X is a \"YYYY-MM-DD\" string."
  (and (stringp x) (string-match-p "\\`[0-9]\\{4\\}-[0-9]\\{2\\}-[0-9]\\{2\\}\\'" x)))

(defun sem-secrets--date (str)
  "Time value of the date STR (\"YYYY-MM-DD\"), at midnight."
  (date-to-time (concat str " 00:00:00")))

(defun sem-secrets--due (f)
  "Next rotation date (a time value), or nil if nothing is due.
The earlier of :rotated + :rotate-every and :expires minus
`sem-secrets-expiry-lead-days'.  :rotated unknown means today."
  (let* ((every (sem-secrets--get f :rotate-every))
         (rotated (sem-secrets--get f :rotated))
         (expires (sem-secrets--get f :expires))
         (by-rotation
          (when (integerp every)
            (if (sem-secrets--date-p rotated)
                (time-add (sem-secrets--date rotated) (days-to-time every))
              ;; date unknown -- rotate now
              (sem-secrets--date (format-time-string "%Y-%m-%d")))))
         (by-expiry
          (when (sem-secrets--date-p expires)
            (time-subtract (sem-secrets--date expires)
                           (days-to-time sem-secrets-expiry-lead-days)))))
    (when (memq (sem-secrets--get f :status) '(live))
      (if (and by-rotation by-expiry)
          (if (time-less-p by-expiry by-rotation) by-expiry by-rotation)
        (or by-rotation by-expiry)))))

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
            (kind (symbol-name (sem-secrets--get f :kind)))
            (expires (sem-secrets--get f :expires)))
        (when due
          (setq expires (and (sem-secrets--date-p expires) expires))
          (format "* TODO Rotate %s%s :secret:%s:\n  SCHEDULED: <%s>%s\n  :PROPERTIES:\n  :SECRET:   %s\n  :END:\n"
                  name (if expires (format " (expires %s)" expires) "")
                  (replace-regexp-in-string "-" "_" kind)
                  (format-time-string "%Y-%m-%d %a" due)
                  (if expires
                      (format " DEADLINE: <%s>"
                              (format-time-string "%Y-%m-%d %a" (sem-secrets--date expires)))
                    "")
                  name))))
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

(defun sem-secrets--read-date (prompt &optional default)
  "Read \"YYYY-MM-DD\" or empty input (returns nil) with PROMPT."
  (let ((s (string-trim (read-string prompt nil nil default))))
    (cond ((string-empty-p s) nil)
          ((sem-secrets--date-p s) s)
          (t (user-error "Not a YYYY-MM-DD date: %S" s)))))

(defun sem-secrets--read-new-expiry (name)
  "For NAME with :expires, ask for the new expiry date (nil = keep)."
  (when-let* ((f (sem-secrets--find name))
              (old (sem-secrets--get f :expires)))
    (sem-secrets--read-date
     (format "%s: new expiry date of the new value (YYYY-MM-DD, empty = keep %s): "
             name old))))

(defun sem-secrets-mark-rotated (name &optional date expires)
  "Set :rotated DATE (default today) for NAME and regenerate rotation.org.
EXPIRES, when non-nil, replaces :expires (the new value's expiry date).
Interactively, a secret with :expires asks for the new date."
  (interactive
   (let ((name (sem-secrets--read-name "Rotated: ")))
     (list name nil (sem-secrets--read-new-expiry name))))
  (let ((date (or date (format-time-string "%Y-%m-%d"))))
    (sem-secrets--edit-registry
     (lambda ()
       (sem-secrets--set-prop name :rotated date)
       (when expires (sem-secrets--set-prop name :expires expires))))
    (sem-secrets-generate-rotation)
    (message "sem-secrets: %s :rotated %s%s" name date
             (if expires (format " :expires %s" expires) ""))
    date))

(defun sem-secrets--after-todo-state-change ()
  "DONE on a task with :SECRET: -> mark-rotated (after org-todo returns)."
  (when (and (equal org-state "DONE")
             (org-entry-get nil "SECRET"))
    (let ((name (intern (org-entry-get nil "SECRET"))))
      ;; regeneration changes the buffer -- run it after org-todo finishes
      (run-at-time 0 nil
                   (lambda ()
                     (sem-secrets-mark-rotated
                      name nil (sem-secrets--read-new-expiry name)))))))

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

;;;; Secret Service backend (KeePassXC)
;;
;; KeePassXC 2.7-2.8 (src/fdosecrets): CreateItem takes the entry's place
;; from the "Path" attribute -- Collection::doNewItem splits it into
;; groups (created if missing, below the exposed group) and the title.
;; Then Item::setProperties sets the title from the Label and rejects the
;; attributes: "Path" is one of Item::ReadOnlyAttributes, so the prompt
;; ends "dismissed" and the value is never written.  The entry itself
;; stays, and this client is authorized for it.  So: CreateItem with
;; Path, find the entry by Path, then Item.SetSecret.  If a later
;; KeePassXC accepts Path in CreateItem, SetSecret just writes the same
;; value again.
;;
;; KeePassXC also exposes only entries of the groups that existed when the
;; database was unlocked (Collection::connectGroupSignalRecursive runs on
;; unlock; no handler connects groups added later).  An entry that
;; CreateItem puts into a new group has no D-Bus object until the database
;; is locked and unlocked again, and SearchItems returns "/" for it.

(defvar secrets-session-path)
(defvar secrets-service)
(defvar secrets-interface-collection)
(defvar secrets-interface-item)
(defvar secrets-interface-service)
(defvar secrets-path)
(declare-function secrets-unlock-collection "secrets" (collection))
(declare-function secrets-open-session "secrets" (&optional reopen))
(declare-function secrets-prompt "secrets" (prompt))
(declare-function secrets-empty-path "secrets" (path))
(declare-function dbus-call-method "dbus" (bus service path interface method &rest args))
(declare-function dbus-get-property "dbus" (bus service path interface property))
(declare-function dbus-ping "dbus" (bus service &optional timeout))
(declare-function dbus-string-to-byte-array "dbus" (string))

(defun sem-secrets--ss-find (collection-path path)
  "Object paths of the items whose Path attribute is PATH.
KeePassXC answers \"/\" for an entry it has but does not expose yet (see
above); that signals a `user-error' saying what to do."
  (let ((items (dbus-call-method :session secrets-service collection-path
                                 secrets-interface-collection "SearchItems"
                                 `(:array (:dict-entry "Path" ,path)))))
    (when (member "/" items)
      (user-error "KeePassXC has the entry %s but does not expose it over \
D-Bus yet (its group is new; KeePassXC exposes new groups only after the \
database is locked and unlocked).  The value is NOT stored.  Lock and \
unlock the database in KeePassXC, then run this command again" path))
    items))

(defun sem-secrets--ss-store (vault value &optional replace)
  "Create the KeePassXC entry VAULT (relative to the Secret Service group)
holding VALUE as its password, over the Secret Service.  If the entry
exists: with REPLACE, set its password to VALUE; else signal an error.
Return the item's object path."
  (require 'secrets)
  ;; not `secrets-enabled': it is set only if the service ran when
  ;; secrets.el was loaded
  (unless (dbus-ping :session secrets-service 2000)
    (user-error "No Secret Service on the session bus (is KeePassXC running?)"))
  (let* ((path (concat "/" vault))
         (coll (secrets-unlock-collection sem-secrets-secret-service-collection)))
    (when (or (null coll) (secrets-empty-path coll))
      (user-error "Secret Service collection %S not found or still locked"
                  sem-secrets-secret-service-collection))
    ;; a fresh session: the cached one dies when KeePassXC restarts
    (secrets-open-session t)
    (let ((existing (sem-secrets--ss-find coll path)))
      (cond ((cdr existing)
             (user-error "More than one entry %s in the Secret Service" path))
            ((and existing (not replace))
             (user-error "KeePassXC already has an entry %s" path))
            (existing
             (sem-secrets--ss-set-secret (car existing) value)
             (car existing))
            (t (sem-secrets--ss-create coll vault path value))))))

(defun sem-secrets--ss-secret (value)
  "Secret Service secret struct of VALUE and its byte list (to wipe)."
  (let ((bytes (dbus-string-to-byte-array value)))
    (cons `(:struct :object-path ,secrets-session-path
                    (:array :signature "y") ,bytes
                    "text/plain; charset=utf-8")
          bytes)))

(defun sem-secrets--wipe-bytes (bytes)
  "Overwrite the integers of the D-Bus byte list BYTES."
  (let ((tail (cdr bytes)))
    (while tail
      (when (integerp (car tail)) (setcar tail 0))
      (setq tail (cdr tail)))))

(defun sem-secrets--ss-set-secret (item value)
  "Set the password of Secret Service ITEM to VALUE.
The item is unlocked first: KeePassXC asks whether this client may
access the entry."
  (let ((unlocked (dbus-call-method :session secrets-service secrets-path
                                    secrets-interface-service "Unlock"
                                    `(:array :object-path ,item))))
    (unless (member item (car unlocked))
      (secrets-prompt (cadr unlocked))))
  (let ((secret (sem-secrets--ss-secret value)))
    (unwind-protect
        (dbus-call-method :session secrets-service item
                          secrets-interface-item "SetSecret" (car secret))
      (sem-secrets--wipe-bytes (cdr secret)))))

(defun sem-secrets--ss-create (coll vault path value)
  "Create entry VAULT (attribute Path = PATH) holding VALUE in COLL."
  (let* ((pair (sem-secrets--ss-secret value))
         (secret (car pair))
         (bytes (cdr pair)))
    (unwind-protect
        (let ((created (dbus-call-method
                        :session secrets-service coll
                        secrets-interface-collection "CreateItem"
                        `(:array
                          (:dict-entry ,(concat secrets-interface-item ".Label")
                                       (:variant ,(file-name-nondirectory vault)))
                          (:dict-entry ,(concat secrets-interface-item ".Attributes")
                                       (:variant (:array (:dict-entry "Path" ,path)))))
                        secret
                        nil)))
          ;; the result is ignored: KeePassXC dismisses it (see above)
          (secrets-prompt (cadr created))
          (let ((item (car (sem-secrets--ss-find coll path))))
            (unless item
              (error "KeePassXC did not create %s (dismissed?)" path))
            (dbus-call-method :session secrets-service item
                              secrets-interface-item "SetSecret" secret)
            (let ((got (cadr (assoc "Path" (dbus-get-property
                                            :session secrets-service item
                                            secrets-interface-item "Attributes")))))
              (unless (equal got path)
                (error "Secret Service entry landed at %S, not %S" got path)))
            item))
      ;; the byte list holds the value; overwrite it
      (sem-secrets--wipe-bytes bytes))))

(defvar sem-secrets-secret-service-store-function #'sem-secrets--ss-store
  "Function (VAULT VALUE) that stores VALUE in the Secret Service entry VAULT.
Tests replace it with a stub.")

(defvar sem-secrets-secret-service-update-function
  (lambda (vault value) (sem-secrets--ss-store vault value t))
  "Function (VAULT VALUE) that sets the Secret Service entry VAULT to VALUE,
creating it when missing.  Tests replace it with a stub.")

(defun sem-secrets--kp-path (vault exposed)
  "keepassxc-cli entry path of VAULT (EXPOSED: inside the Secret Service group)."
  (if exposed (concat sem-secrets-keepassxc-exposed-group "/" vault) vault))

(defun sem-secrets--store-value (vault value exposed)
  "Store VALUE at VAULT with the configured backend.
EXPOSED: the entry is inside the Secret Service group.  Return the
backend used."
  (if (and exposed (eq sem-secrets-store-backend 'secret-service))
      (progn (funcall sem-secrets-secret-service-store-function vault value)
             'secret-service)
    (let* ((db-pass (funcall sem-secrets-db-password-function))
           (stdin (concat db-pass "\n" value "\n")))
      (unwind-protect
          ;; keepassxc-cli add does not create missing groups
          ;; (Group::addEntryWithPath): they must exist in the database
          (sem-secrets--call sem-secrets-keepassxc-cli stdin
                             "add" "-q" "-p" sem-secrets-keepassxc-database
                             (sem-secrets--kp-path vault exposed))
        (clear-string db-pass)
        (clear-string stdin)))
    'keepassxc-cli))

;;;; Commands

(defun sem-secrets--read-name (prompt)
  (intern (completing-read prompt
                           (mapcar (lambda (f) (symbol-name (sem-secrets--name f)))
                                   (sem-secrets-read-registry))
                           nil t)))

(defun sem-secrets--all-consumers ()
  (delete-dups (mapcan (lambda (f) (copy-sequence (sem-secrets--get f :consumers)))
                       (sem-secrets-read-registry))))

(defun sem-secrets--all-groups (&optional forms)
  "Groups of the registry's :vault paths, with their parents, sorted."
  (let (acc)
    (dolist (f (or forms (sem-secrets-read-registry)))
      (let ((vault (sem-secrets--get f :vault)))
        (when (stringp vault)
          (let ((parts (butlast (split-string vault "/"))))
            (while parts
              (push (string-join parts "/") acc)
              (setq parts (butlast parts)))))))
    (sort (delete-dups acc) #'string<)))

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

(defun sem-secrets--read-register-args ()
  "Interactive arguments of `sem-secrets-register'."
  (let* ((forms (sem-secrets-read-registry))
         (name-str (string-trim (read-string "Secret name (ENV_NAME for env): ")))
         (name (if (string-empty-p name-str)
                   (user-error "Empty name")
                 (intern name-str)))
         (kind (intern (completing-read "Kind (default env): "
                                        '("env" "file" "ssh-auth" "ssh-sign")
                                        nil t nil nil "env")))
         (exposed (pcase kind
                    ('env t)
                    ('file (y-or-n-p "Do programs read it through the Secret Service? "))
                    (_ nil)))
         (group (string-trim
                 (completing-read
                  (format "KeePassXC group%s (e.g. AI/deepseek): "
                          (if exposed
                              (format " under %s" sem-secrets-keepassxc-exposed-group)
                            ""))
                  (sem-secrets--all-groups forms))
                 "/+" "/+"))
         (title (if (eq kind 'env)
                    name-str
                  (read-string "Entry title (lower-case-words): " nil nil
                               (downcase (replace-regexp-in-string "_" "-" name-str)))))
         (vault (concat group "/" title))
         (all (mapcar #'symbol-name (sem-secrets--all-consumers)))
         (consumers (let (acc c)
                      (while (not (string-empty-p
                                   (setq c (completing-read
                                            (format "Consumer %s(RET to finish): "
                                                    (if acc (format "%S " (reverse acc)) ""))
                                            all))))
                        (push (intern c) acc))
                      (nreverse acc)))
         (every (read-number "Rotate every N days (0 = no rotation): " 90))
         (expires (sem-secrets--read-date
                   "Expires at the provider (YYYY-MM-DD, empty = never): ")))
    (list name kind vault consumers (and (> every 0) every) expires exposed)))

;;;###autoload
(defun sem-secrets-register (name kind vault consumers
                                  &optional rotate-every expires exposed)
  "Add secret NAME to the registry and KeePassXC.
KIND: env, file, ssh-auth or ssh-sign.  VAULT: entry path in the
database, \"Group/.../title\"; for EXPOSED entries (every env secret;
a file only when programs read it) relative to the Secret Service group
`sem-secrets-keepassxc-exposed-group'.  CONSUMERS: list of symbols.
ROTATE-EVERY: days, or nil for no rotation.  EXPIRES: \"YYYY-MM-DD\" when
the provider invalidates the value (a token with a lifetime), or nil.

env/file: the value is read with `read-passwd' and stored by
`sem-secrets-store-backend' (default: over the Secret Service into the
running KeePassXC); it never touches the disk and is cleared after use.
ssh-auth/ssh-sign: the key is generated in a temporary directory and
imported with keepassxc-cli.  The registry form is appended only after
the value is stored."
  (interactive (sem-secrets--read-register-args))
  (when (eq kind 'env) (setq exposed t))
  (when (sem-secrets--find name)
    (user-error "%s is already in the registry" name))
  (unless (sem-secrets--vault-path-p vault)
    (user-error "Entry path %S: use Group/title-in-lower-case or Group/ENV_NAME" vault))
  (when (and (eq kind 'env)
             (not (string-suffix-p (concat "/" (symbol-name name)) vault)))
    (user-error "Entry path %S: an env entry is titled with the variable name (Group/service/%s)"
                vault name))
  (when (and expires (not (sem-secrets--date-p expires)))
    (user-error "Expiry %S: use YYYY-MM-DD" expires))
  (when (and rotate-every (not (and (integerp rotate-every) (> rotate-every 0))))
    (user-error "Rotate every %S: a positive number of days" rotate-every))
  (let* ((extra
          (pcase kind
            ((or 'ssh-auth 'ssh-sign)
             (let* ((db-pass (funcall sem-secrets-db-password-function))
                    (pub (unwind-protect (sem-secrets--new-ssh-key name db-pass vault)
                           (clear-string db-pass))))
               (list :public (car pub) :public-fingerprint (cdr pub))))
            ((or 'env 'file)
             (let ((value (read-passwd (format "Value of %s: " name) t)))
               (unwind-protect
                   (if (string-empty-p value)
                       (user-error "Empty value")
                     (sem-secrets--store-value vault value exposed)
                     (when (eq kind 'env)
                       (sem-secrets--record-value-hash name value)))
                 (clear-string value)))
             nil)
            (_ (user-error "Kind %s: register it by hand" kind))))
         (plist (append (list :kind kind :vault vault)
                        extra
                        (list :consumers consumers)
                        (and rotate-every (list :rotate-every rotate-every))
                        (and expires (list :expires expires))
                        (list :rotated (format-time-string "%Y-%m-%d")
                              :status 'live))))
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
    (message "sem-secrets: %s registered (%s); next rotation %s" name vault
             (if-let* ((due (sem-secrets--due (sem-secrets--find name))))
                 (format-time-string "%Y-%m-%d" due)
               "none"))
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
    (sem-secrets-mark-rotated name nil (sem-secrets--read-new-expiry name))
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
         (due (sem-secrets--due f))
         (text (format "%s [%s, %s] %s\n  consumers: %s\n  registered at: %s\n  copies: %s\n  rotated: %s, every %s days, expires %s, next rotation %s"
                       name (sem-secrets--get f :kind) (sem-secrets--get f :status)
                       (or (sem-secrets--get f :vault) "")
                       (mapconcat #'prin1-to-string (sem-secrets--get f :consumers) " ")
                       (mapconcat #'prin1-to-string (sem-secrets--get f :registered-at) " ")
                       (or (sem-secrets--get f :copies) "—")
                       (or (sem-secrets--get f :rotated) "—")
                       (or (sem-secrets--get f :rotate-every) "—")
                       (or (sem-secrets--get f :expires) "—")
                       (if due (format-time-string "%Y-%m-%d" due) "—"))))
    (when (called-interactively-p 'any) (message "%s" text))
    text))

;;;; secrets/value-hashes.tsv

(defun sem-secrets--value-hashes-file ()
  (expand-file-name "secrets/value-hashes.tsv" sem-secrets-repo))

(defun sem-secrets-value-fingerprint (value)
  "(LENGTH . SHA256-12) of VALUE, exactly as bin/sem-kdbx-check computes it:
the length in characters and the first 12 hex digits of the sha256 of
the UTF-8 bytes.  Both sides are tested against
tests/value-hashes/vectors.tsv."
  (cons (length value)
        (substring (secure-hash 'sha256 (encode-coding-string value 'utf-8 t))
                   0 12)))

(defun sem-secrets--record-value-hash (name value)
  "Set the line of NAME in secrets/value-hashes.tsv from VALUE.
The lines stay sorted by name (byte order, like `LC_ALL=C sort')."
  (let* ((file (sem-secrets--value-hashes-file))
         (fp (sem-secrets-value-fingerprint value))
         (key (symbol-name name))
         (line (format "%s\tyes\t%d\t%s" key (car fp) (cdr fp))))
    (with-temp-buffer
      (if (file-exists-p file)
          (insert-file-contents file)
        (insert "name\tset\tlength\tsha256_12\n"))
      (goto-char (point-min))
      (forward-line 1)                  ; the header
      (let ((done nil))
        (while (and (not done) (not (eobp)))
          (let ((cur (car (split-string
                           (buffer-substring (point) (line-end-position))
                           "\t"))))
            (cond ((string= cur key)
                   (delete-region (point) (line-end-position))
                   (insert line)
                   (setq done t))
                  ((and (not (string-empty-p cur)) (string< key cur))
                   (insert line "\n")
                   (setq done t))
                  (t (forward-line 1)))))
        (unless done
          (unless (bolp) (insert "\n"))
          (insert line "\n")))
      (write-region (point-min) (point-max) file nil 'silent))))

;;;; Update a value

(defun sem-secrets--update-value (vault value exposed)
  "Set the entry VAULT to VALUE with the configured backend.
EXPOSED: the entry is inside the Secret Service group.  The Secret
Service backend creates a missing entry; keepassxc-cli edits an
existing one only.  Return the backend used."
  (if (and exposed (eq sem-secrets-store-backend 'secret-service))
      (progn (funcall sem-secrets-secret-service-update-function vault value)
             'secret-service)
    (let* ((db-pass (funcall sem-secrets-db-password-function))
           (stdin (concat db-pass "\n" value "\n")))
      (unwind-protect
          ;; GUESSED: like `add -p', `edit -p' reads the new password
          ;; from stdin once when stdin is not a terminal
          (sem-secrets--call sem-secrets-keepassxc-cli stdin
                             "edit" "-q" "-p" sem-secrets-keepassxc-database
                             (sem-secrets--kp-path vault exposed))
        (clear-string db-pass)
        (clear-string stdin)))
    'keepassxc-cli))

(defun sem-secrets--updatable-p (f)
  "Non-nil if F is an env or file secret whose value can be set here."
  (and (memq (sem-secrets--get f :kind) '(env file))
       (memq (sem-secrets--get f :status) '(live eval quarantine))
       (stringp (sem-secrets--get f :vault))))

(defun sem-secrets--update-annotation (forms)
  "Completion annotation: kind, status, rotated, expires, vault."
  (lambda (candidate)
    (when-let* ((f (sem-secrets--find (intern candidate) forms)))
      (format "  %-4s %-10s rotated %-10s expires %-10s %s"
              (sem-secrets--get f :kind) (sem-secrets--get f :status)
              (or (sem-secrets--get f :rotated) "-")
              (or (sem-secrets--get f :expires) "-")
              (sem-secrets--get f :vault)))))

(defun sem-secrets--read-update-args ()
  "Interactive arguments of `sem-secrets-update'."
  (let* ((forms (sem-secrets-read-registry))
         (names (mapcar (lambda (f) (symbol-name (sem-secrets--name f)))
                        (seq-filter #'sem-secrets--updatable-p forms)))
         (completion-extra-properties
          (list :annotation-function (sem-secrets--update-annotation forms)))
         (name (intern (completing-read "Update the value of: " names nil t)))
         (f (sem-secrets--find name forms))
         (exposed (or (eq (sem-secrets--get f :kind) 'env)
                      (y-or-n-p (format "Is %s inside %s (read through the \
Secret Service)? " name sem-secrets-keepassxc-exposed-group))))
         (old (sem-secrets--get f :expires))
         (expires (sem-secrets--read-date
                   (format "Expiry of the new value (YYYY-MM-DD, empty = %s): "
                           (if old (format "keep %s" old) "never"))))
         (value (read-passwd (format "New value of %s: " name) t)))
    (list name value expires exposed)))

;;;###autoload
(defun sem-secrets-update (name value &optional expires exposed)
  "Set the value of the registry secret NAME (env or file) to VALUE.
The value goes to KeePassXC like in `sem-secrets-register' (Secret
Service by default; a missing entry is created, so a stub form of the
registry gets its first value this way); then :rotated becomes today,
EXPIRES (\"YYYY-MM-DD\", nil = keep) replaces :expires, and a stub
with :status eval becomes live.  EXPOSED: the entry is inside the
Secret Service group (always for env).  VALUE is cleared afterwards.
Interactively: pick the secret from the registry, then the expiry and
the value."
  (interactive (sem-secrets--read-update-args))
  (unwind-protect
      (let ((f (sem-secrets--find name)))
        (unless (and f (sem-secrets--updatable-p f))
          (user-error "%s: not an env/file secret with a :vault" name))
        (when (string-empty-p value) (user-error "Empty value"))
        (when (and expires (not (sem-secrets--date-p expires)))
          (user-error "Expiry %S: use YYYY-MM-DD" expires))
        (let ((backend (sem-secrets--update-value
                        (sem-secrets--get f :vault) value
                        (or exposed (eq (sem-secrets--get f :kind) 'env))))
              (today (format-time-string "%Y-%m-%d")))
          (when (eq (sem-secrets--get f :kind) 'env)
            (sem-secrets--record-value-hash name value))
          (sem-secrets--edit-registry
           (lambda ()
             (sem-secrets--set-prop name :rotated today)
             (when expires (sem-secrets--set-prop name :expires expires))
             (when (eq (sem-secrets--get f :status) 'eval)
               (sem-secrets--set-prop name :status 'live))))
          (sem-secrets-generate-rotation)
          (message "sem-secrets: %s updated via %s; :rotated %s%s"
                   name backend today
                   (if expires (format " :expires %s" expires) ""))
          name))
    (clear-string value)))

;;;; Dashboard

(defun sem-secrets--days-left (time)
  "Whole days from today to TIME (negative when past)."
  (floor (/ (float-time (time-subtract
                         time (sem-secrets--date
                               (format-time-string "%Y-%m-%d"))))
            86400)))

(defun sem-secrets--dashboard-entries ()
  "`tabulated-list-entries' of the dashboard, the most urgent first."
  (let* ((forms (seq-remove (lambda (f) (eq (sem-secrets--get f :status) 'alias))
                            (sem-secrets-read-registry)))
         (rows
          (mapcar
           (lambda (f)
             (let* ((due (sem-secrets--due f))
                    (expires (sem-secrets--get f :expires))
                    (exp-time (and (sem-secrets--date-p expires)
                                   (sem-secrets--date expires)))
                    (left (and due (sem-secrets--days-left due)))
                    (face (cond ((null left) 'shadow)
                                ((<= left 0) 'error)
                                ((<= left sem-secrets-expiry-lead-days) 'warning)
                                (t 'default))))
               (list (sem-secrets--name f)
                     (vector
                      (propertize (symbol-name (sem-secrets--name f)) 'face face)
                      (format "%s" (sem-secrets--get f :kind))
                      (format "%s" (sem-secrets--get f :status))
                      (format "%s" (or (sem-secrets--get f :rotated) "-"))
                      (format "%s" (or (sem-secrets--get f :rotate-every) "-"))
                      (if exp-time
                          (propertize expires 'face
                                      (if (<= (sem-secrets--days-left exp-time) 0)
                                          'error 'default))
                        "-")
                      (if due (format-time-string "%Y-%m-%d" due) "-")
                      (if left (propertize (number-to-string left) 'face face)
                        "-")))))
           forms)))
    (sort rows
          (lambda (a b)
            (let ((x (aref (cadr a) 6)) (y (aref (cadr b) 6)))
              (cond ((equal x "-") nil)
                    ((equal y "-") t)
                    (t (string< x y))))))))

(defvar-keymap sem-secrets-dashboard-mode-map
  :doc "Keys of the secrets dashboard."
  "RET" #'sem-secrets-dashboard-where
  "u" #'sem-secrets-dashboard-update
  "m" #'sem-secrets-dashboard-mark-rotated
  "f" #'sem-secrets-dashboard-visit)

(define-derived-mode sem-secrets-dashboard-mode tabulated-list-mode
  "Secrets"
  "Registry secrets by due date: rotation (`:rotate-every') and expiry
\(`:expires' minus `sem-secrets-expiry-lead-days').  Red: due or
expired; yellow: due within the lead days.  RET where, u update the
value, m mark rotated, f visit the form, g refresh."
  (setq tabulated-list-format
        [("Secret" 28 t) ("Kind" 9 t) ("Status" 10 t) ("Rotated" 11 t)
         ("Every" 6 nil :right-align t) ("Expires" 11 t) ("Due" 11 t)
         ("Days" 6 nil :right-align t)])
  (setq tabulated-list-padding 1)
  (add-hook 'tabulated-list-revert-hook
            (lambda () (setq tabulated-list-entries
                             (sem-secrets--dashboard-entries)))
            nil t)
  (tabulated-list-init-header))

;;;###autoload
(defun sem-secrets-dashboard ()
  "Show the registry secrets by due date (rotation and expiry)."
  (interactive)
  (with-current-buffer (get-buffer-create "*secrets*")
    (sem-secrets-dashboard-mode)
    (setq tabulated-list-entries (sem-secrets--dashboard-entries))
    (tabulated-list-print)
    (pop-to-buffer (current-buffer))))

(defun sem-secrets--dashboard-name ()
  (or (tabulated-list-get-id) (user-error "No secret on this line")))

(defun sem-secrets-dashboard-where ()
  "Show where the secret at point is used."
  (interactive)
  (sem-secrets-where (sem-secrets--dashboard-name)))

(defun sem-secrets-dashboard-update ()
  "Set a new value for the secret at point (`sem-secrets-update')."
  (interactive)
  (let* ((name (sem-secrets--dashboard-name))
         (f (sem-secrets--find name)))
    (unless (sem-secrets--updatable-p f)
      (user-error "%s: not an env/file secret with a :vault" name))
    (let* ((old (sem-secrets--get f :expires))
           (exposed (or (eq (sem-secrets--get f :kind) 'env)
                        (y-or-n-p (format "Is %s inside %s? " name
                                          sem-secrets-keepassxc-exposed-group))))
           (expires (sem-secrets--read-date
                     (format "Expiry of the new value (YYYY-MM-DD, empty = %s): "
                             (if old (format "keep %s" old) "never")))))
      (sem-secrets-update name (read-passwd (format "New value of %s: " name) t)
                          expires exposed)))
  (revert-buffer))

(defun sem-secrets-dashboard-mark-rotated ()
  "Mark the secret at point rotated today."
  (interactive)
  (let ((name (sem-secrets--dashboard-name)))
    (sem-secrets-mark-rotated name nil (sem-secrets--read-new-expiry name)))
  (revert-buffer))

(defun sem-secrets-dashboard-visit ()
  "Visit the registry form of the secret at point."
  (interactive)
  (let ((name (sem-secrets--dashboard-name)))
    (find-file (sem-secrets--registry-file))
    (sem-secrets--goto-form name)))

;;;###autoload
(defun sem-secrets-open-rotation ()
  "Regenerate rotation.org and show it with `sem-secrets-org-mode' on."
  (interactive)
  (sem-secrets-org-mode 1)
  (find-file (sem-secrets-generate-rotation)))

;;;###autoload
(defun sem-secrets-open-registry ()
  "Visit secrets/registry.sexp (data only: never evaluate it)."
  (interactive)
  (find-file (sem-secrets--registry-file)))

;;;###autoload (autoload 'sem-secrets-command-map "sem-secrets" nil t 'keymap)
(defvar-keymap sem-secrets-command-map
  :doc "Secret registry commands (C-c x in the Emacs Desktop)."
  "a" #'sem-secrets-register
  "u" #'sem-secrets-update
  "d" #'sem-secrets-dashboard
  "r" #'sem-secrets-rotate
  "w" #'sem-secrets-where
  "m" #'sem-secrets-mark-rotated
  "o" #'sem-secrets-open-rotation
  "g" #'sem-secrets-generate-rotation
  "f" #'sem-secrets-open-registry)
(fset 'sem-secrets-command-map sem-secrets-command-map)

(provide 'sem-secrets)
;;; sem-secrets.el ends here

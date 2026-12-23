;;; desktop-agent-launch.el --- Launch menu for ACP agents -*- lexical-binding: t; -*-

;;; Commentary:
;; `C-c a d r' opens `my-agent-launch': a transient that describes one
;; agent launch before it happens.
;;
;;   Agent      an account from `my-desktop-agent-launch-accounts'
;;              (TOOL@PROFILE, as in sysconfig's agents/accounts.scm).
;;   Isolation  podman (a sem-dev-container launcher), guix (guix shell
;;              --container on the host store) or none (the host).
;;   Guix inside  guix isolation only: the agent also gets the host's
;;              guix (daemon socket, the store read-only, ~/.cache/guix),
;;              e.g. for an agent that builds sysconfig through its pin.
;;   Secrets    env secrets from the sysconfig registry
;;              (secrets/registry.sexp, read with `sem-secrets').  The
;;              account starts with its own: the env secrets whose
;;              consumers list `agent:TOOL@PROFILE'.  More can be added
;;              by fuzzy search over the registry, each under a variable
;;              name of its own (default: the registry name).  Switching
;;              the account resets the list to the new account's own.
;;   SSH keys   ssh-auth secrets of the registry, to be served by a
;;              per-launch ssh-agent.
;;   Mounts     extra host directories, read-only or read-write.
;;   MCP        host MCP servers of `my-desktop-agent-launch-mcp-servers'
;;              (sysconfig's home/mcp.scm), e.g. github-ro: read-only
;;              GitHub whose token stays on the host.  The launch starts
;;              the server's systemd unit, reads its bearer key from
;;              $XDG_RUNTIME_DIR and hands URL and key to the agent in
;;              ACP session/new (agent-shell's :mcp-servers); podman
;;              launches get the port forwarded (--forward-port).
;;
;; A configuration can be saved as a named preset in the project's
;; .dir-locals.el (`my-agent-launch-presets', a safe local variable:
;; plain data, checked by `my-agent-launch-presets-safe-p').  Presets
;; hold registry names and variable names, never values or vault paths:
;; the registry stays the one source of truth.
;;
;; C-c C-c starts the agent (not RET: in a terminal buffer such as
;; ghostel, <return> belongs to the terminal and never reaches the menu
;; as RET).  It goes through `sem-agent-run' (sysconfig's
;; agents/sem-agent-run, installed by its home configuration).  Emacs
;; passes it names and KeePassXC paths only; the launcher reads the
;; values over the Secret Service (KeePassXC lists the entries and asks
;; once), loads the SSH keys into an ssh-agent of that launch, and runs
;; the sem-dev-container launcher (podman) or the host ACP adapter
;; (none), or `guix shell --container' with the tool's profile built
;; by sysconfig (guix; only claude so far).  `d' shows the
;; command and the launcher's --dry-run without starting anything.
;;
;; The shell keeps its launch in `my-agent-launch-spec';
;; `my-agent-launch-started-functions' lets desktop-work.el file it.
;; `my-agent-launch-run' starts or resumes a session from a state
;; without the menu.  The old harness prompt stays on `C-c a d p'
;; (`my-dsh-acp-open').

;;; Code:

(require 'cl-lib)
(require 'seq)
(require 'subr-x)
(require 'transient)
(require 'desktop-config-defs)
(require 'desktop-dsh-acp)
(require 'sem-secrets nil t)

(declare-function sem-secrets-read-registry "sem-secrets" (&optional file))

;; ------------------------------------------------------------------
;; Presets in .dir-locals.el
;; ------------------------------------------------------------------

(defvar-local my-agent-launch-presets nil
  "Agent launch presets of a project, set in its .dir-locals.el.
An alist of (NAME . PLIST), NAME a string.  PLIST keys:
  :agent      account string, like \"claude@personal\"
  :isolation  podman, guix or none
  :with-guix  non-nil: the host's guix inside (guix isolation only)
  :secrets    list of (REGISTRY-NAME . VARIABLE), symbol . string
  :ssh        list of registry names (ssh-auth secrets)
  :mounts     list of (DIRECTORY . MODE), string . ro or rw
  :mcp        list of MCP server names (symbols), see
              `my-desktop-agent-launch-mcp-servers'
Only data; see `my-agent-launch-presets-safe-p'.")

(defun my-agent-launch--preset-safe-p (preset)
  "Non-nil when PRESET is a well-formed (NAME . PLIST)."
  (and (consp preset)
       (stringp (car preset))
       (let ((plist (cdr preset)) (ok t))
         (and (proper-list-p plist)
              (cl-evenp (length plist))
              (progn
                (while (and ok plist)
                  (let ((key (pop plist)) (val (pop plist)))
                    (setq ok
                          (pcase key
                            (:agent (stringp val))
                            (:isolation (memq val '(podman guix none)))
                            (:with-guix (booleanp val))
                            (:secrets
                             (and (proper-list-p val)
                                  (seq-every-p
                                   (lambda (e) (and (consp e) (symbolp (car e))
                                                    (stringp (cdr e))))
                                   val)))
                            (:ssh (and (proper-list-p val)
                                       (seq-every-p #'symbolp val)))
                            (:mcp (and (proper-list-p val)
                                       (seq-every-p #'symbolp val)))
                            (:mounts
                             (and (proper-list-p val)
                                  (seq-every-p
                                   (lambda (e) (and (consp e) (stringp (car e))
                                                    (memq (cdr e) '(ro rw))))
                                   val)))
                            (_ nil)))))
                ok)))))

(defun my-agent-launch-presets-safe-p (value)
  "Non-nil when VALUE is a safe `my-agent-launch-presets' value."
  (and (proper-list-p value)
       (seq-every-p #'my-agent-launch--preset-safe-p value)))

(put 'my-agent-launch-presets 'safe-local-variable
     #'my-agent-launch-presets-safe-p)

(defun my-agent-launch--project-presets (root)
  "Return the presets from the .dir-locals.el of ROOT."
  (with-temp-buffer
    (setq default-directory root)
    (let ((enable-local-variables :safe))
      (hack-dir-local-variables))
    (alist-get 'my-agent-launch-presets dir-local-variables-alist)))

;; ------------------------------------------------------------------
;; Registry
;; ------------------------------------------------------------------

(defvar my-agent-launch--registry-function #'sem-secrets-read-registry
  "Function of no arguments returning the registry forms.
Tests replace it.")

(defun my-agent-launch--registry ()
  "Return the registry forms, (secret NAME . PLIST)."
  (unless (functionp my-agent-launch--registry-function)
    (user-error "Agent launch: `sem-secrets' is not installed"))
  (funcall my-agent-launch--registry-function))

(defun my-agent-launch--get (form key)
  "Return KEY of registry FORM."
  (plist-get (cddr form) key))

(defun my-agent-launch--form (name forms)
  "Return the registry form NAME among FORMS."
  (seq-find (lambda (f) (eq (cadr f) name)) forms))

(defun my-agent-launch--vault (form forms)
  "Return the KeePassXC path of FORM, following an alias in FORMS."
  (if-let* ((target (my-agent-launch--get form :alias-of)))
      (my-agent-launch--get (my-agent-launch--form target forms) :vault)
    (my-agent-launch--get form :vault)))

(defun my-agent-launch--env-candidates (forms)
  "Env secrets of FORMS that can be given to an agent."
  (seq-filter (lambda (f)
                (and (eq (my-agent-launch--get f :kind) 'env)
                     (memq (my-agent-launch--get f :status) '(live alias))))
              forms))

(defun my-agent-launch--ssh-candidates (forms)
  "SSH keys of FORMS that can be given to an agent."
  (seq-filter (lambda (f)
                (and (eq (my-agent-launch--get f :kind) 'ssh-auth)
                     (eq (my-agent-launch--get f :status) 'live)))
              forms))

(defun my-agent-launch--tool (account)
  "Return the tool part of ACCOUNT (\"claude@work\" -> \"claude\")."
  (car (split-string account "@")))

(defun my-agent-launch--profile (account)
  "Return the profile part of ACCOUNT (\"claude@work\" -> \"work\")."
  (cadr (split-string account "@")))

(defun my-agent-launch--own-secrets (account forms)
  "Env secrets of FORMS that the registry grants to ACCOUNT.
Only the consumer `agent:ACCOUNT' counts: `run-TOOL' is what the
podman launcher passes today, not what the account needs."
  (let ((consumer (intern (concat "agent:" account))))
    (seq-filter (lambda (f)
                  (memq consumer (my-agent-launch--get f :consumers)))
                (my-agent-launch--env-candidates forms))))

;; ------------------------------------------------------------------
;; Launch state
;; ------------------------------------------------------------------

;; The state is a plist:
;;   :root       project directory
;;   :agent      account string
;;   :isolation  podman, guix or none
;;   :with-guix  non-nil: the host's guix inside (guix isolation only)
;;   :secrets    list of (NAME . VARIABLE), the account's own first
;;   :ssh        list of registry names
;;   :mounts     list of (DIRECTORY . MODE)
;;   :mcp        list of MCP server names
;;   :preset     name of the preset loaded last, or nil

(defvar my-agent-launch--state nil
  "Launch being edited in `my-agent-launch'.")

(defvar my-agent-launch--last-states (make-hash-table :test #'equal)
  "Project root -> the state launched last there.")

(defun my-agent-launch--default-state (root account)
  "Fresh state for ROOT with ACCOUNT and its own secrets."
  (list :root root
        :agent account
        :isolation my-desktop-agent-launch-default-isolation
        :with-guix nil
        :secrets (mapcar (lambda (f) (cons (cadr f) (symbol-name (cadr f))))
                         (my-agent-launch--own-secrets
                          account (my-agent-launch--registry)))
        :ssh nil
        :mounts nil
        :mcp (my-agent-launch--default-mcp)
        :preset nil))

(defun my-agent-launch--default-mcp ()
  "Names of the MCP servers that are on in a new launch."
  (mapcar #'car (seq-filter (lambda (s) (plist-get (cdr s) :default))
                            my-desktop-agent-launch-mcp-servers)))

(defun my-agent-launch--state-from-preset (root preset)
  "State for ROOT from PRESET, a (NAME . PLIST)."
  (let ((plist (cdr preset)))
    (list :root root
          :agent (or (plist-get plist :agent)
                     (car my-desktop-agent-launch-accounts))
          :isolation (or (plist-get plist :isolation)
                         my-desktop-agent-launch-default-isolation)
          :with-guix (and (plist-get plist :with-guix) t)
          :secrets (copy-tree (plist-get plist :secrets))
          :ssh (copy-sequence (plist-get plist :ssh))
          :mounts (copy-tree (plist-get plist :mounts))
          ;; A preset saved before MCP existed gets the defaults.
          :mcp (if (plist-member plist :mcp)
                   (copy-sequence (plist-get plist :mcp))
                 (my-agent-launch--default-mcp))
          :preset (car preset))))

(defun my-agent-launch--state-to-preset (name state)
  "Preset NAME from STATE (no root, no values)."
  (cons name
        (list :agent (plist-get state :agent)
              :isolation (plist-get state :isolation)
              :with-guix (and (plist-get state :with-guix) t)
              :secrets (copy-tree (plist-get state :secrets))
              :ssh (copy-sequence (plist-get state :ssh))
              :mounts (copy-tree (plist-get state :mounts))
              :mcp (copy-sequence (plist-get state :mcp)))))

(defun my-agent-launch--root ()
  "Project root of the current context."
  (if (fboundp 'my-dsh-acp--project-root)
      (my-dsh-acp--project-root)
    (file-name-as-directory (expand-file-name default-directory))))

(defun my-agent-launch--initial-state (root)
  "State to open the menu with for ROOT.
The state launched last in ROOT, else the preset named \"default\" of
the project, else the first account with its own secrets."
  (or (copy-tree (gethash root my-agent-launch--last-states))
      (when-let* ((preset (assoc "default"
                                 (my-agent-launch--project-presets root))))
        (my-agent-launch--state-from-preset root preset))
      (my-agent-launch--default-state
       root (car my-desktop-agent-launch-accounts))))

(defmacro my-agent-launch--update (key fn)
  "Set KEY of the state to (FN old-value)."
  `(setq my-agent-launch--state
         (plist-put my-agent-launch--state ,key
                    (funcall ,fn (plist-get my-agent-launch--state ,key)))))

;; ------------------------------------------------------------------
;; Display
;; ------------------------------------------------------------------

(defun my-agent-launch--choices (choices current &optional names)
  "Render CHOICES with CURRENT highlighted, like transient switches.
NAMES maps a choice to its label (default: `format' %s)."
  (concat
   (propertize "[" 'face 'transient-delimiter)
   (mapconcat (lambda (c)
                (propertize (if names (alist-get c names) (format "%s" c))
                            'face (if (equal c current)
                                      'transient-value
                                    'transient-inactive-value)))
              choices
              (propertize "|" 'face 'transient-delimiter))
   (propertize "]" 'face 'transient-delimiter)))

(defconst my-agent-launch--isolation-names
  '((podman . "podman") (guix . "guix shell") (none . "host"))
  "Labels of the isolation modes.")

(defun my-agent-launch--own-names ()
  "Registry names that the current agent owns."
  (mapcar #'cadr (my-agent-launch--own-secrets
                  (plist-get my-agent-launch--state :agent)
                  (my-agent-launch--registry))))

(defun my-agent-launch--secret-lines ()
  "One info line per selected secret."
  (let ((forms (my-agent-launch--registry))
        (own (my-agent-launch--own-names)))
    (or (mapcar
         (lambda (entry)
           (let* ((form (my-agent-launch--form (car entry) forms))
                  (vault (and form (my-agent-launch--vault form forms))))
             (format "  %s %s %s%s"
                     (propertize (cdr entry) 'face 'transient-value)
                     (propertize "<-" 'face 'transient-delimiter)
                     (or vault (propertize (format "%s: not in the registry"
                                                   (car entry))
                                           'face 'error))
                     (if (memq (car entry) own)
                         (propertize "  (own)" 'face 'shadow)
                       ""))))
         (plist-get my-agent-launch--state :secrets))
        (list (propertize "  none" 'face 'shadow)))))

(defun my-agent-launch--ssh-lines ()
  "One info line per selected SSH key."
  (let ((forms (my-agent-launch--registry)))
    (or (mapcar (lambda (name)
                  (let ((form (my-agent-launch--form name forms)))
                    (format "  %s %s"
                            (propertize (symbol-name name)
                                        'face 'transient-value)
                            (propertize
                             (or (and form (my-agent-launch--get form :vault))
                                 "not in the registry")
                             'face 'shadow))))
                (plist-get my-agent-launch--state :ssh))
        (list (propertize "  none" 'face 'shadow)))))

(defun my-agent-launch--mount-lines ()
  "One info line per extra mount."
  (or (mapcar (lambda (m)
                (format "  %s %s"
                        (propertize (car m) 'face 'transient-value)
                        (propertize (symbol-name (cdr m)) 'face 'shadow)))
              (plist-get my-agent-launch--state :mounts))
      (list (propertize "  none" 'face 'shadow))))

(defun my-agent-launch--mcp-lines ()
  "One info line per MCP server, on or off."
  (let ((on (plist-get my-agent-launch--state :mcp)))
    (or (append
         (mapcar (lambda (s)
                   (format "  %s %s  %s"
                           (propertize (symbol-name (car s)) 'face
                                       (if (memq (car s) on)
                                           'transient-value
                                         'transient-inactive-value))
                           (propertize (if (memq (car s) on) "on" "off")
                                       'face 'shadow)
                           (propertize (or (plist-get (cdr s) :doc) "")
                                       'face 'shadow)))
                 my-desktop-agent-launch-mcp-servers)
         (mapcar (lambda (name)
                   (propertize (format "  %s: not in \
`my-desktop-agent-launch-mcp-servers'" name) 'face 'error))
                 (seq-remove (lambda (n)
                               (assq n my-desktop-agent-launch-mcp-servers))
                             on)))
        (list (propertize "  none configured" 'face 'shadow)))))

(defun my-agent-launch--info-children (lines-fn)
  "Transient :setup-children function showing LINES-FN above the keys."
  (lambda (children)
    (append (transient-parse-suffixes
             'my-agent-launch
             (mapcar (lambda (line) (list :info line :format "%d"))
                     (funcall lines-fn)))
            children)))

(defun my-agent-launch--header ()
  "Menu header: project and preset."
  (format "Launch agent in %s%s"
          (propertize (abbreviate-file-name
                       (plist-get my-agent-launch--state :root))
                      'face 'transient-value)
          (if-let* ((preset (plist-get my-agent-launch--state :preset)))
              (format "  (preset %s)" (propertize preset 'face
                                                  'transient-value))
            "")))

;; ------------------------------------------------------------------
;; Commands: agent and isolation
;; ------------------------------------------------------------------

(defun my-agent-launch--set-agent (account)
  "Switch to ACCOUNT and give it only its own secrets.
Secrets added for the previous account are dropped: a key meant for
one agent must not follow the cursor to another."
  (setq my-agent-launch--state
        (plist-put my-agent-launch--state :agent account))
  (setq my-agent-launch--state
        (plist-put my-agent-launch--state :secrets
                   (mapcar (lambda (n) (cons n (symbol-name n)))
                           (my-agent-launch--own-names)))))

(transient-define-suffix my-agent-launch-cycle-agent (&optional pick)
  "Switch to the next agent account; with prefix PICK, choose one."
  :transient t
  :description (lambda ()
                 (concat "Agent      "
                         (my-agent-launch--choices
                          my-desktop-agent-launch-accounts
                          (plist-get my-agent-launch--state :agent))))
  (interactive "P")
  (let* ((accounts my-desktop-agent-launch-accounts)
         (current (plist-get my-agent-launch--state :agent))
         (next (if pick
                   (completing-read "Agent: " accounts nil t)
                 (or (cadr (member current accounts)) (car accounts)))))
    (my-agent-launch--set-agent next)))

(transient-define-suffix my-agent-launch-cycle-isolation ()
  "Switch to the next isolation mode."
  :transient t
  :description (lambda ()
                 (concat "Isolation  "
                         (my-agent-launch--choices
                          (mapcar #'car my-agent-launch--isolation-names)
                          (plist-get my-agent-launch--state :isolation)
                          my-agent-launch--isolation-names)))
  (interactive)
  (my-agent-launch--update
   :isolation
   (lambda (current)
     (let ((modes (mapcar #'car my-agent-launch--isolation-names)))
       (or (cadr (memq current modes)) (car modes))))))

(transient-define-suffix my-agent-launch-toggle-guix ()
  "Give the agent the host's guix, or take it away (guix isolation)."
  :transient t
  :inapt-if-not (lambda ()
                  (eq (plist-get my-agent-launch--state :isolation) 'guix))
  :description (lambda ()
                 (concat "Guix inside "
                         (my-agent-launch--choices
                          '(nil t)
                          (and (plist-get my-agent-launch--state :with-guix) t)
                          '((nil . "off") (t . "on")))))
  (interactive)
  (my-agent-launch--update :with-guix (lambda (old) (not old))))

;; ------------------------------------------------------------------
;; Commands: secrets, SSH keys, mounts
;; ------------------------------------------------------------------

(defun my-agent-launch--annotate (forms)
  "Completion annotation of registry names: vault path and consumers."
  (lambda (candidate)
    (when-let* ((form (my-agent-launch--form (intern candidate) forms)))
      (format "  %s  %s"
              (propertize (or (my-agent-launch--vault form forms) "")
                          'face 'completions-annotations)
              (propertize (mapconcat #'symbol-name
                                     (my-agent-launch--get form :consumers)
                                     " ")
                          'face 'shadow)))))

(transient-define-suffix my-agent-launch-add-secret ()
  "Add an env secret from the registry under a variable name."
  :transient t
  :description "add secret"
  (interactive)
  (let* ((forms (my-agent-launch--registry))
         (taken (mapcar #'car (plist-get my-agent-launch--state :secrets)))
         (names (mapcar (lambda (f) (symbol-name (cadr f)))
                        (seq-remove (lambda (f) (memq (cadr f) taken))
                                    (my-agent-launch--env-candidates forms))))
         (completion-extra-properties
          (list :annotation-function (my-agent-launch--annotate forms)))
         (name (completing-read "Secret: " names nil t))
         (var (read-string (format "Variable for %s: " name) name)))
    (unless (string-match-p "\\`[A-Za-z_][A-Za-z0-9_]*\\'" var)
      (user-error "Not a variable name: %s" var))
    (when (rassoc var (plist-get my-agent-launch--state :secrets))
      (user-error "Variable %s is already given" var))
    (my-agent-launch--update
     :secrets (lambda (old) (append old (list (cons (intern name) var)))))))

(transient-define-suffix my-agent-launch-remove-secret ()
  "Remove a secret from the launch."
  :transient t
  :description "remove secret"
  (interactive)
  (let* ((entries (plist-get my-agent-launch--state :secrets))
         (choices (mapcar (lambda (e) (cons (format "%s <- %s" (cdr e) (car e))
                                            e))
                          entries)))
    (unless choices (user-error "No secrets to remove"))
    (let ((entry (cdr (assoc (completing-read "Remove: " choices nil t)
                             choices))))
      (my-agent-launch--update :secrets (lambda (old) (remove entry old))))))

(transient-define-suffix my-agent-launch-reset-secrets ()
  "Give the agent only its own secrets."
  :transient t
  :description "only own secrets"
  (interactive)
  (my-agent-launch--update
   :secrets (lambda (_)
              (mapcar (lambda (n) (cons n (symbol-name n)))
                      (my-agent-launch--own-names)))))

(transient-define-suffix my-agent-launch-add-ssh ()
  "Add an SSH key of the registry."
  :transient t
  :description "add SSH key"
  (interactive)
  (let* ((forms (my-agent-launch--registry))
         (taken (plist-get my-agent-launch--state :ssh))
         (names (mapcar (lambda (f) (symbol-name (cadr f)))
                        (seq-remove (lambda (f) (memq (cadr f) taken))
                                    (my-agent-launch--ssh-candidates forms))))
         (completion-extra-properties
          (list :annotation-function (my-agent-launch--annotate forms))))
    (unless names (user-error "No more SSH keys in the registry"))
    (let ((name (intern (completing-read "SSH key: " names nil t))))
      (my-agent-launch--update :ssh (lambda (old) (append old (list name)))))))

(transient-define-suffix my-agent-launch-remove-ssh ()
  "Remove an SSH key from the launch."
  :transient t
  :description "remove SSH key"
  (interactive)
  (let ((keys (plist-get my-agent-launch--state :ssh)))
    (unless keys (user-error "No SSH keys to remove"))
    (let ((name (intern (completing-read "Remove SSH key: "
                                         (mapcar #'symbol-name keys) nil t))))
      (my-agent-launch--update :ssh (lambda (old) (delq name old))))))

(transient-define-suffix my-agent-launch-add-mount ()
  "Add a host directory to the launch."
  :transient t
  :description "add mount"
  (interactive)
  (let* ((dir (abbreviate-file-name
               (directory-file-name
                (read-directory-name "Mount directory: " nil nil t))))
         (mode (intern (completing-read (format "%s mode: " dir)
                                        '("ro" "rw") nil t nil nil "ro"))))
    (my-agent-launch--update
     :mounts (lambda (old)
               (append (seq-remove (lambda (m) (equal (car m) dir)) old)
                       (list (cons dir mode)))))))

(transient-define-suffix my-agent-launch-remove-mount ()
  "Remove an extra mount from the launch."
  :transient t
  :description "remove mount"
  (interactive)
  (let ((mounts (plist-get my-agent-launch--state :mounts)))
    (unless mounts (user-error "No mounts to remove"))
    (let ((dir (completing-read "Remove mount: " (mapcar #'car mounts) nil t)))
      (my-agent-launch--update
       :mounts (lambda (old) (seq-remove (lambda (m) (equal (car m) dir))
                                         old))))))

(transient-define-suffix my-agent-launch-toggle-mcp ()
  "Turn an MCP server on or off for this launch."
  :transient t
  :description "toggle MCP server"
  (interactive)
  (let ((names (mapcar (lambda (s) (symbol-name (car s)))
                       my-desktop-agent-launch-mcp-servers)))
    (unless names
      (user-error "No `my-desktop-agent-launch-mcp-servers'"))
    (let ((name (intern (completing-read "MCP server: " names nil t))))
      (my-agent-launch--update
       :mcp (lambda (old)
              (if (memq name old) (remq name old)
                (append old (list name))))))))

;; ------------------------------------------------------------------
;; Commands: presets
;; ------------------------------------------------------------------

(transient-define-suffix my-agent-launch-load-preset ()
  "Load a preset of this project."
  :transient t
  :description "load preset"
  (interactive)
  (let* ((root (plist-get my-agent-launch--state :root))
         (presets (my-agent-launch--project-presets root)))
    (unless presets
      (user-error "No `my-agent-launch-presets' in %s.dir-locals.el" root))
    (let ((name (completing-read "Preset: " (mapcar #'car presets) nil t)))
      (setq my-agent-launch--state
            (my-agent-launch--state-from-preset root
                                                (assoc name presets))))))

(transient-define-suffix my-agent-launch-save-preset ()
  "Save the current configuration as a preset in .dir-locals.el."
  :transient t
  :description "save preset"
  (interactive)
  (let* ((root (plist-get my-agent-launch--state :root))
         (presets (my-agent-launch--project-presets root))
         (name (completing-read "Save as preset: " (mapcar #'car presets)
                                nil nil nil nil
                                (or (plist-get my-agent-launch--state :preset)
                                    "default")))
         (preset (my-agent-launch--state-to-preset
                  name my-agent-launch--state))
         (new (append (assoc-delete-all name (copy-alist presets))
                      (list preset))))
    (when (or (not (assoc name presets))
              (y-or-n-p (format "Replace preset %s? " name)))
      (let ((default-directory root))
        (save-window-excursion
          (add-dir-local-variable nil 'my-agent-launch-presets new)
          (save-buffer)
          (kill-buffer)))
      (setq my-agent-launch--state
            (plist-put my-agent-launch--state :preset name))
      (message "Agent launch: preset %s saved in %s.dir-locals.el"
               name (abbreviate-file-name root)))))

;; ------------------------------------------------------------------
;; Launch
;; ------------------------------------------------------------------

(defvar-local my-agent-launch-spec nil
  "The launch state of this agent-shell: names only, no values.")

(defvar my-agent-launch-started-functions nil
  "Functions called with (BUFFER STATE) once a launch has its shell.")

(defvar my-agent-launch--initial nil
  "State to open the menu with instead of the project's last one.
Let-bound by callers of `my-agent-launch' (desktop-work.el).")

(defun my-agent-launch--require-vault (name kinds forms)
  "Return the KeePassXC path of registry secret NAME.
NAME must be in FORMS with a :kind among KINDS."
  (let ((form (my-agent-launch--form name forms)))
    (unless (and form (memq (my-agent-launch--get form :kind) kinds))
      (user-error "Agent launch: %s is not a %s secret of the registry"
                  name (mapconcat #'symbol-name kinds "/")))
    (or (my-agent-launch--vault form forms)
        (user-error "Agent launch: %s has no :vault" name))))

(defun my-agent-launch--argv (state)
  "The `sem-agent-run' command line of STATE.
Variable names and KeePassXC paths only; the launcher reads the
values."
  (let ((forms (my-agent-launch--registry)))
    (append
     (list my-desktop-agent-launch-command
           "--account" (plist-get state :agent)
           "--isolation" (symbol-name (plist-get state :isolation))
           "--root" (directory-file-name
                     (expand-file-name (plist-get state :root))))
     (when (my-agent-launch--with-guix-p state) (list "--with-guix"))
     (mapcan (lambda (entry)
               (list "--secret"
                     (format "%s=%s" (cdr entry)
                             (my-agent-launch--require-vault
                              (car entry) '(env) forms))))
             (plist-get state :secrets))
     (mapcan (lambda (name)
               (list "--ssh" (my-agent-launch--require-vault
                              name '(ssh-auth) forms)))
             (plist-get state :ssh))
     (mapcan (lambda (m)
               (list "--mount" (format "%s:%s"
                                       (expand-file-name (car m)) (cdr m))))
             (plist-get state :mounts))
     (mapcan (lambda (port) (list "--forward-port" (number-to-string port)))
             (my-agent-launch--forward-ports state)))))

(defun my-agent-launch--mcp-specs (state)
  "The (NAME . PLIST) of every MCP server of STATE."
  (mapcar (lambda (name)
            (or (assq name my-desktop-agent-launch-mcp-servers)
                (user-error "Agent launch: MCP server %s is not in \
`my-desktop-agent-launch-mcp-servers'" name)))
          (plist-get state :mcp)))

(defun my-agent-launch--forward-ports (state)
  "Host ports STATE's MCP servers need forwarded (podman only)."
  (when (eq (plist-get state :isolation) 'podman)
    (delete-dups (delq nil (mapcar (lambda (s) (plist-get (cdr s) :port))
                                   (my-agent-launch--mcp-specs state))))))

(defvar my-agent-launch--start-service-function
  #'my-agent-launch--start-service
  "Function of a systemd user unit name that starts it.  Tests replace it.")

(defun my-agent-launch--start-service (unit)
  "Start systemd user UNIT and wait for it (KeePassXC may ask first)."
  (with-temp-buffer
    (let ((status (call-process "systemctl" nil t nil
                                "--user" "start" unit)))
      (unless (eq status 0)
        (user-error "Agent launch: systemctl --user start %s failed: %s \
\(see journalctl --user -u %s)" unit (string-trim (buffer-string)) unit)))))

(defun my-agent-launch--runtime-dir ()
  "The user's runtime directory ($XDG_RUNTIME_DIR)."
  (or (getenv "XDG_RUNTIME_DIR")
      (format "/run/user/%d" (user-uid))))

(defun my-agent-launch--mcp-servers (state)
  "agent-shell :mcp-servers of STATE: start the units, read the keys.
The bearer keys go to the agent only (in ACP session/new); nothing is
stored."
  (mapcar
   (lambda (spec)
     (let* ((plist (cdr spec))
            (unit (plist-get plist :service))
            (file (plist-get plist :bearer-file)))
       (when unit (funcall my-agent-launch--start-service-function unit))
       `((name . ,(symbol-name (car spec)))
         (type . "http")
         (url . ,(plist-get plist :url))
         (headers
          . ,(when file
               (let ((path (expand-file-name
                            file (my-agent-launch--runtime-dir))))
                 (unless (file-readable-p path)
                   (user-error "Agent launch: no bearer key %s (is %s \
running?)" path (or unit (car spec))))
                 (list `((name . "Authorization")
                         (value . ,(concat
                                    "Bearer "
                                    (string-trim
                                     (with-temp-buffer
                                       (insert-file-contents path)
                                       (buffer-string)))))))))))))
   (my-agent-launch--mcp-specs state)))

(defun my-agent-launch--with-guix-p (state)
  "Non-nil when STATE gives the agent the host's guix."
  (and (eq (plist-get state :isolation) 'guix)
       (plist-get state :with-guix)))

(defun my-agent-launch--harness (state)
  "The ACP harness of the account of STATE (its tool)."
  (let* ((tool (my-agent-launch--tool (plist-get state :agent)))
         (harness (intern-soft tool)))
    (unless (and harness (assq harness my-dsh-acp--harnesses)
                 (my-dsh-acp--harness-get harness :launcher))
      (user-error "Agent launch: no ACP harness for tool %s" tool))
    harness))

(defun my-agent-launch--format-command (argv)
  "Shell text of ARGV, one option (with its value) per line."
  (let ((quote (lambda (a)
                 (if (string-match-p "\\`[-A-Za-z0-9_@%+=:,./^$~]+\\'" a)
                     a
                   (shell-quote-argument a))))
        (lines nil) (line nil))
    (dolist (a argv)
      (when (and line (string-prefix-p "-" a)
                 ;; a lone option value stays on its option's line
                 (not (and (= (length line) 1)
                           (string-prefix-p "--" (car line)))))
        (push (string-join (nreverse line) " ") lines)
        (setq line nil))
      (push (funcall quote a) line))
    (when line (push (string-join (nreverse line) " ") lines))
    (string-join (nreverse lines) " \\\n    ")))

(defun my-agent-launch--dry-run (argv)
  "Output of ARGV with --dry-run, or a note why there is none."
  (if (not (executable-find (car argv)))
      (format "%s is not on `exec-path' (sysconfig home profile)\n"
              (car argv))
    (with-temp-buffer
      (let ((status (apply #'process-file (car argv) nil t nil
                           (append (cdr argv) '("--dry-run")))))
        (concat (buffer-string)
                (if (eq status 0) "" (format "(exit %s)\n" status)))))))

(defun my-agent-launch--plan-text (state)
  "Human-readable text of the launch of STATE, with the launcher's dry run."
  (let ((argv (my-agent-launch--argv state)))
    (concat
     "Agent launch (nothing was started)\n\n"
     (format "Project:    %s\n" (plist-get state :root))
     (format "Agent:      %s\n" (plist-get state :agent))
     (format "Isolation:  %s%s\n"
             (alist-get (plist-get state :isolation)
                        my-agent-launch--isolation-names)
             (if (my-agent-launch--with-guix-p state)
                 ", with the host's guix" ""))
     (format "MCP:        %s\n\n"
             (if-let* ((specs (my-agent-launch--mcp-specs state)))
                 (mapconcat (lambda (s)
                              (format "%s (%s)" (car s)
                                      (plist-get (cdr s) :url)))
                            specs ", ")
               "none"))
     "Command:\n  " (my-agent-launch--format-command argv)
     "\n\nWhat it would run (--dry-run):\n"
     (let ((default-directory (plist-get state :root)))
       (my-agent-launch--dry-run argv)))))

(defun my-agent-launch--show-plan (state)
  "Show the launch of STATE in a buffer."
  (with-current-buffer (get-buffer-create "*agent launch plan*")
    (let ((inhibit-read-only t))
      (erase-buffer)
      (insert (my-agent-launch--plan-text state))
      (goto-char (point-min))
      (special-mode))
    (display-buffer (current-buffer))))

(defun my-agent-launch--remember (state)
  "Keep STATE as the last launch of its project."
  (puthash (plist-get state :root)
           (my-agent-launch--state-from-preset
            (plist-get state :root)
            (my-agent-launch--state-to-preset (plist-get state :preset) state))
           my-agent-launch--last-states))

(defun my-agent-launch-run (state &optional session-id)
  "Start the agent of launch STATE; with SESSION-ID, resume that session.
Return the agent-shell buffer."
  (let* ((harness (my-agent-launch--harness state))
         (argv (my-agent-launch--argv state))
         (mcp (my-agent-launch--mcp-servers state))
         (buffer (my-dsh-acp--start
                  (plist-get state :root) harness session-id argv
                  (format "%s %s" (my-dsh-acp--harness-name harness)
                          (plist-get state :agent))
                  mcp)))
    (when (buffer-live-p buffer)
      (with-current-buffer buffer
        (setq my-agent-launch-spec (copy-tree state)))
      (run-hook-with-args 'my-agent-launch-started-functions buffer state))
    buffer))

(transient-define-suffix my-agent-launch-show-plan ()
  "Show what the launch would run, without starting it."
  :transient t
  :description "show plan"
  (interactive)
  (my-agent-launch--show-plan my-agent-launch--state))

(transient-define-suffix my-agent-launch-start ()
  "Launch the agent."
  :description "launch"
  (interactive)
  (let ((state my-agent-launch--state))
    (my-agent-launch--remember state)
    (my-agent-launch-run state)))

;; ------------------------------------------------------------------
;; Menu
;; ------------------------------------------------------------------

(transient-define-prefix my-agent-launch ()
  "Configure and launch an ACP agent for this project."
  :refresh-suffixes t
  [:description my-agent-launch--header
   ("a" my-agent-launch-cycle-agent)
   ("i" my-agent-launch-cycle-isolation)
   ("g" my-agent-launch-toggle-guix)]
  [["Secrets"
    :setup-children (lambda (children)
                      (funcall (my-agent-launch--info-children
                                #'my-agent-launch--secret-lines)
                               children))
    ("s" my-agent-launch-add-secret)
    ("S" my-agent-launch-remove-secret)
    ("0" my-agent-launch-reset-secrets)]]
  [["SSH keys"
    :setup-children (lambda (children)
                      (funcall (my-agent-launch--info-children
                                #'my-agent-launch--ssh-lines)
                               children))
    ("k" my-agent-launch-add-ssh)
    ("K" my-agent-launch-remove-ssh)]
   ["Mounts"
    :setup-children (lambda (children)
                      (funcall (my-agent-launch--info-children
                                #'my-agent-launch--mount-lines)
                               children))
    ("m" my-agent-launch-add-mount)
    ("M" my-agent-launch-remove-mount)]
   ["MCP"
    :setup-children (lambda (children)
                      (funcall (my-agent-launch--info-children
                                #'my-agent-launch--mcp-lines)
                               children))
    ("c" my-agent-launch-toggle-mcp)]]
  [["Preset"
    ("p" my-agent-launch-load-preset)
    ("P" my-agent-launch-save-preset)]
   ["Launch"
    ("d" my-agent-launch-show-plan)
    ("C-c C-c" my-agent-launch-start)]]
  (interactive)
  (setq my-agent-launch--state
        (or (copy-tree my-agent-launch--initial)
            (my-agent-launch--initial-state (my-agent-launch--root))))
  (transient-setup 'my-agent-launch))

(provide 'desktop-agent-launch)
;;; desktop-agent-launch.el ends here

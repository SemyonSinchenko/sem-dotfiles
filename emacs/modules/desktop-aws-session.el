;;; desktop-aws-session.el --- Throwaway EC2 instances for agent sessions -*- lexical-binding: t; -*-

;;; Commentary:
;; Emacs side of `sem-aws-session' (bin/sem-aws-session in sysconfig):
;;
;; - `my-aws-session-up' (C-c b u; C-u C-c b u keeps the instance
;;   running instead of handing it over stopped) asks for a session name, an instance
;;   type and a disk size and runs `sem-aws-session up' in the current
;;   project's root.  The script writes .aws-sessions/NAME.json there,
;;   which an agent session started in the project can read.
;; - `my-aws-session-down' (C-c b k) offers the sessions of the project
;;   (the .aws-sessions/*.json files), asks for confirmation and runs
;;   `sem-aws-session down', which deletes the instance, everything
;;   created with it and the file.
;; - `my-aws-session-list' (C-c b L) lists the sessions alive in AWS.
;;
;; Output goes to a compilation buffer.  The script calls `aws', which on
;; this machine is the wrapper in `my-desktop-aws-session-wrapper-dir' that hands
;; it the admin key from KeePassXC; that directory is put first on PATH
;; for the run, whatever PATH Emacs was started with.

;;; Code:

(require 'compile)
(require 'project)
(require 'desktop-config-defs)

(defvar my-aws-session--type-history nil
  "Instance types given to `my-aws-session-up'.")

(defun my-aws-session--root ()
  "Root of the current project, or `default-directory'."
  (if-let ((pr (project-current)))
      (expand-file-name (project-root pr))
    default-directory))

(defun my-aws-session--default-name (root)
  "A session name from the directory name of ROOT."
  (let ((name (downcase (file-name-nondirectory (directory-file-name root)))))
    (setq name (replace-regexp-in-string "[^a-z0-9-]+" "-" name))
    (setq name (replace-regexp-in-string "\\`-+\\|-+\\'" "" name))
    (substring name 0 (min 31 (length name)))))

(defun my-aws-session--existing (root)
  "Session names with a file in ROOT/.aws-sessions."
  (let ((dir (expand-file-name ".aws-sessions" root)))
    (when (file-directory-p dir)
      (mapcar #'file-name-base (directory-files dir nil "\\.json\\'")))))

(defun my-aws-session--run (root &rest args)
  "Run `sem-aws-session' with ARGS in ROOT, output in a compilation buffer."
  (unless (executable-find my-desktop-aws-session-command)
    (user-error "`%s' not found on `exec-path'" my-desktop-aws-session-command))
  (let* ((default-directory root)
         (wrappers (expand-file-name my-desktop-aws-session-wrapper-dir))
         (process-environment
          (if (file-directory-p wrappers)
              (cons (concat "PATH=" wrappers path-separator (getenv "PATH"))
                    process-environment)
            process-environment))
         (command (mapconcat #'shell-quote-argument
                             (cons my-desktop-aws-session-command args) " ")))
    (compilation-start command 'compilation-mode
                       (lambda (_) (format "*aws-session %s*"
                                           (string-join args " "))))))

;;;###autoload
(defun my-aws-session-up (name type disk &optional running)
  "Create the AWS session NAME (TYPE, DISK GB) for the current project.
The instance is handed over stopped, for the agent to start when its
work is ready; with a prefix argument (RUNNING) it is left running."
  (interactive
   (let ((root (my-aws-session--root)))
     (list (read-string "Session name: " (my-aws-session--default-name root))
           (read-string (format "Instance type (default %s): "
                                my-desktop-aws-session-default-type)
                        nil 'my-aws-session--type-history
                        my-desktop-aws-session-default-type)
           (read-number "Disk, GB: " my-desktop-aws-session-default-disk)
           current-prefix-arg)))
  (apply #'my-aws-session--run (my-aws-session--root) "up" name
         "--type" type "--disk" (number-to-string disk)
         (and running '("--running"))))

;;;###autoload
(defun my-aws-session-down (name)
  "Delete the AWS session NAME and its file in the current project."
  (interactive
   (let ((names (my-aws-session--existing (my-aws-session--root))))
     (list (completing-read "Delete AWS session: " names nil nil nil nil
                            (car names)))))
  (when (yes-or-no-p (format "Delete the instance of session %s and all its \
resources? " name))
    (my-aws-session--run (my-aws-session--root) "down" name)))

;;;###autoload
(defun my-aws-session-list ()
  "List the AWS sessions alive in the default region."
  (interactive)
  (my-aws-session--run (my-aws-session--root) "list"))

(provide 'desktop-aws-session)
;;; desktop-aws-session.el ends here

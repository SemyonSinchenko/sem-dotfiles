;;; sem-state-files.el --- backups, auto-saves and locks in the state directory -*- lexical-binding: t; -*-

;;; Commentary:
;; Emacs writes backups (file~), auto-saves (#file#) and lock files
;; (.#file, dangling symlinks) next to the edited file by default:
;; into repositories, including this config.  Here they go under
;; `user-emacs-directory' (the state directory, ~/.local/share/emacs),
;; one subdirectory each.  Loaded by all three entry points, after
;; `user-emacs-directory' is final.

;;; Code:

(defun sem-state-files--dir (name)
  "Directory NAME under `user-emacs-directory', created with mode 700."
  (let ((dir (file-name-as-directory
              (expand-file-name name user-emacs-directory))))
    (unless (file-directory-p dir)
      (make-directory dir t)
      (set-file-modes dir #o700))
    dir))

(let ((backups (sem-state-files--dir "backups"))
      (auto-saves (sem-state-files--dir "auto-save"))
      (locks (sem-state-files--dir "locks")))
  (setq backup-directory-alist `(("." . ,backups))
        ;; t: encode the full path into the name, so equal names from
        ;; different directories do not collide.
        auto-save-file-name-transforms `((".*" ,auto-saves t))
        lock-file-name-transforms `((".*" ,locks t))))

(provide 'sem-state-files)
;;; sem-state-files.el ends here

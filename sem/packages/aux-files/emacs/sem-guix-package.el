;;; sem-guix-package.el --- package.el when a Guix profile provides packages -*- lexical-binding: t; -*-

;;; Commentary:
;; The Emacs configs are written for package.el (`use-package-always-ensure
;; t', `package-install', `package-vc-install').  In a Guix profile the
;; packages are already on `load-path': there is nothing to install and no
;; network is needed.  This file turns installation into a no-op and records
;; what the profile lacks:
;;
;;   (when (getenv "SEM_EMACS_PROFILE") (require 'sem-guix-package))
;;
;; -- one line at the top of early-init.el.
;; `sem-guix-package-missing' lists packages missing from the profile: that
;; is a gap in the manifest (home/emacs.scm), not a reason to install from
;; MELPA.

;;; Code:

(require 'package)
(defvar use-package-ensure-function)

(defvar sem-guix-package-missing nil
  "Packages the config asked to install that are missing from the profile.")

(defvar sem-guix-package-library-alias
  '((dbx-el . "dbx") (python-mode . "python-mode")
    (yasnippet-snippets . "yasnippet-snippets")
    (catppuccin-theme . "catppuccin-theme")
    (embark-consult . "embark-consult"))
  "Package -> library name, where they differ.")

(defun sem-guix-package-present-p (pkg)
  "Non-nil if package PKG is built in or on `load-path'."
  (or (package-built-in-p pkg)
      (locate-library (or (alist-get pkg sem-guix-package-library-alias)
                          (symbol-name pkg)))))

(defun sem-guix-package--note (pkg)
  (unless (or (sem-guix-package-present-p pkg)
              (memq pkg sem-guix-package-missing))
    (push pkg sem-guix-package-missing)
    (message "[sem-guix] not in profile %s: %s"
             (getenv "SEM_EMACS_PROFILE") pkg))
  nil)

(setq package-archives nil
      package-enable-at-startup nil
      ;; elpa/ from an old installation must not leak into the profile.
      package-user-dir (expand-file-name "sem-guix-no-elpa"
                                         temporary-file-directory)
      package-directory-list nil)

(advice-add 'package-installed-p :override
            (lambda (pkg &optional _min)
              (and (symbolp pkg) (sem-guix-package-present-p pkg) t)))
(advice-add 'package-install :override
            (lambda (pkg &rest _) (sem-guix-package--note
                                   (if (package-desc-p pkg)
                                       (package-desc-name pkg)
                                     pkg))))
(advice-add 'package-refresh-contents :override #'ignore)
(advice-add 'package-vc-install :override
            (lambda (spec &rest _)
              (sem-guix-package--note (if (consp spec) (car spec) spec))))

;; :ensure in use-package: check presence, install nothing.
(defun sem-guix-package--ensure (name args _state &optional _no-refresh)
  (let ((pkg (if (symbolp (car-safe args)) (car args) name)))
    (when (and pkg (symbolp pkg) (not (eq pkg t)))
      (sem-guix-package--note pkg))
    t))
(setq use-package-ensure-function #'sem-guix-package--ensure)
(with-eval-after-load 'use-package-ensure
  (setq use-package-ensure-function #'sem-guix-package--ensure))
;; `:vc' in use-package: same story.
(with-eval-after-load 'use-package-core
  (advice-add 'use-package-vc-install :override
              (lambda (arg &rest _) (sem-guix-package--note (car-safe arg)))))

(provide 'sem-guix-package)
;;; sem-guix-package.el ends here

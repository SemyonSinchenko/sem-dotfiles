;;; sem-guix-packages.el --- Packages only from the Guix profile -*- lexical-binding: t; -*-

;;; Commentary:
;; sysconfig starts every Emacs through a launcher that sets
;; SEM_EMACS_PROFILE and puts that profile's packages on `load-path'
;; (home/emacs.scm in sysconfig); Guix's site-start registers them with
;; package.el, so `package-installed-p' sees them.  Then nothing is
;; downloaded: no package archives, `package-install', `package-vc-install'
;; or use-package :ensure/:vc downloads.  A package missing from the
;; profile only gives a warning that names it: add it to home/emacs.scm.
;; Removing a package from home/emacs.scm removes it from the profile, so
;; there is no stale elpa/ copy.
;;
;; Without SEM_EMACS_PROFILE (Emacs started some other way) this file does
;; nothing and the configs use package.el as before.

;;; Code:

(require 'package)
(defvar use-package-always-ensure)
(defvar use-package-ensure-function)

(defvar sem-guix-profile (getenv "SEM_EMACS_PROFILE")
  "Name of the Guix Emacs profile, or nil when not started by sysconfig.")

(defun sem-guix--missing (pkg)
  "Warn that PKG is not in the Guix profile."
  (display-warning
   'sem-guix
   (format "%s is not in the Guix profile emacs-%s; add it to home/emacs.scm"
           pkg sem-guix-profile)))

(defun sem-guix--refuse (_orig pkg &rest _)
  "Advice for package installers: warn about PKG instead of installing."
  (sem-guix--missing (cond ((package-desc-p pkg) (package-desc-name pkg))
                           ((consp pkg) (car pkg))
                           (t pkg)))
  nil)

(defun sem-guix--ensure (name args _state)
  "`use-package-ensure-function': warn about missing packages, never install.
NAME is the use-package name, ARGS the :ensure values."
  (dolist (ensure args)
    (let ((pkg (cond ((eq ensure t) name)
                     ((consp ensure) (car ensure))
                     ((symbolp ensure) ensure))))
      (when (and pkg
                 (not (package-installed-p pkg))
                 (not (locate-library (symbol-name pkg))))
        (sem-guix--missing pkg)))))

(when sem-guix-profile
  (setq package-archives nil)
  (package-initialize)                  ; descriptors of the profile packages
  (advice-add 'package-install :around #'sem-guix--refuse)
  (advice-add 'package-vc-install :around #'sem-guix--refuse)
  (advice-add 'package-refresh-contents :override #'ignore)
  (require 'use-package)
  (setq use-package-always-ensure nil
        use-package-ensure-function #'sem-guix--ensure))

(provide 'sem-guix-packages)
;;; sem-guix-packages.el ends here

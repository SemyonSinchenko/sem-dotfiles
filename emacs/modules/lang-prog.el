;;; lang-prog.el --- Programming language specific configurations -*- lexical-binding: t; -*-

;;; Commentary:
;; This module configures specific programming languages (Python, Java, Scala, Rust, etc.).
;; It handles mode hooks, LSP server connections (via Eglot), and formatters.

;;; Code:

(require 'project)
(defvar eglot-server-programs)

;; --- Python ---
(defun my/python-venv-autoload ()
  "Автоматически активирует .venv в корне проекта, если он существует.
Меняет `exec-path` и `process-environment` локально для буфера, чтобы
Eglot и Apheleia использовали локальные ruff/mypy/etc."
  (interactive)
  ;; Пытаемся найти корень проекта
  (when-let* ((project (project-current nil))
              (root (project-root project))
              (venv-bin (expand-file-name ".venv/bin" root)))
    ;; Если папка bin существует
    (when (file-directory-p venv-bin)
      ;; 1. Добавляем в exec-path (чтобы Emacs видел бинарники)
      (setq-local exec-path (cons venv-bin exec-path))
      
      ;; 2. Добавляем в PATH (чтобы запускаемые саб-процессы видели бинарники)
      (setq-local process-environment
                  (cons (concat "PATH=" venv-bin ":" (getenv "PATH"))
                        process-environment))
      
      ;; 3. Говорим python-mode использовать именно этот интерпретатор
      (setq-local python-shell-interpreter (expand-file-name "python" venv-bin))
      
      (message "Activated local venv: %s" venv-bin))))

(use-package python-mode
  :ensure t
  :hook
  ((python-mode python-ts-mode) . my/python-venv-autoload)
  ((python-mode python-ts-mode) . eglot-ensure)
  :bind
  (:map python-mode-map ("C-c C-p" . nil)) ;; Отключаем run-python, если мешает
  :config
  (add-hook 'python-mode-hook #'apheleia-mode))

;; Python language server.  Registered here, not in the `python-mode'
;; :config above: that package (MELPA python-mode.el) never loads when
;; treesit-auto opens .py files in the built-in `python-ts-mode', and
;; eglot then falls back to its own list of servers.
(defcustom my-python-lsp-server 'pyrefly
  "Language server eglot runs for Python buffers.
`pyrefly' runs \"pyrefly lsp\" (sysconfig: pyrefly-bin) and `ty' runs
\"ty server\" (ty-bin).  Restart the server (\\[eglot-reconnect]) after
a change."
  :type '(choice (const :tag "pyrefly" pyrefly) (const :tag "ty" ty))
  :group 'eglot)

(defcustom my-python-pyrefly-mode "default"
  "pyrefly preset for projects without pyrefly.toml or [tool.pyrefly].
Pyrefly's own fallback, \"basic\", reports little beyond syntax errors and
missing imports; \"default\" gives the full set of checks, and
\"strict\" adds more (e.g. implicit Any).  A project config wins."
  :type '(choice (const "basic") (const "default") (const "strict")
                 (const "all"))
  :group 'eglot)

(defun my-python-lsp-contact (_interactive)
  "Eglot contact for Python, from `my-python-lsp-server'."
  (pcase my-python-lsp-server
    ('ty '("ty" "server"))
    (_ `("pyrefly" "lsp"
         :initializationOptions
         (:pyrefly (:typeCheckingMode ,my-python-pyrefly-mode))))))

(with-eval-after-load 'eglot
  (setf (alist-get '(python-mode python-ts-mode python-base-mode)
                   eglot-server-programs nil nil #'equal)
        #'my-python-lsp-contact))

;; --- Java (JDTLS) ---

;; jdtls (Guix, jdtls-bin) pins its own JDK; the project's JDK is untouched.
(defun my-eglot-jdtls-contact (_interactive)
  "Generate a unique JDTLS workspace path for the current project."
  (let* ((project-root (expand-file-name (project-root (project-current t))))
         (workspace-id (md5 project-root))
         (workspace-dir (expand-file-name
                         workspace-id
                         (locate-user-emacs-file "jdtls-workspace"))))
    (unless (file-directory-p workspace-dir)
      (make-directory workspace-dir t))
    (list "jdtls" "-data" workspace-dir)))

(use-package java-mode
  :ensure nil
  :init
  (add-to-list 'major-mode-remap-alist '(java-mode . java-ts-mode))
  :hook
  ((java-mode java-ts-mode) . eglot-ensure)
  :config
  (with-eval-after-load 'eglot
    (setf (alist-get '(java-mode java-ts-mode)
                     eglot-server-programs
                     nil nil #'equal)
          #'my-eglot-jdtls-contact)))

;; --- Scala (Metals v1) ---

(defcustom my-use-metals-v2 t
  "If non-nil, use Metals v2 (`metals-v2') instead of Metals v1 for Scala.
Metals v2 comes from the Guix profile (sysconfig: metals-v2); v1 is not
installed there.  Set to nil and restart Emacs to use a `metals' (v1)
from PATH instead."
  :type 'boolean
  :group 'eglot)

(use-package scala-mode
  :ensure t
  :interpreter ("scala" . scala-mode)
  :hook
  (scala-mode . eglot-ensure)
  (scala-mode . (lambda ()
                  (setq-local flymake-no-changes-timeout 2.0)))
  :config
  (with-eval-after-load 'eglot
    (add-to-list 'eglot-server-programs
                 `(scala-mode . ("metals" :initializationOptions (:isHttpEnabled t))))))

(defun my/eglot-metals-build-import ()
  "Run Metals `build-import` via Eglot asynchronously in the current workspace."
  (interactive)
  (unless (eglot-managed-p)
    (user-error "Current buffer is not managed by Eglot"))
  (let ((server (eglot-current-server)))
    (jsonrpc-async-request
     server
     :workspace/executeCommand
     '(:command "build-import" :arguments [])
     :success-fn
     (lambda (result)
       (message "Metals build-import finished: %S" result))
     :error-fn
     (lambda (err)
       (message "Metals build-import failed: %S" err))))
  (message "Sent Metals command asynchronously: build-import"))

(use-package jarchive
  :ensure t
  :defer t
  :config
  (with-eval-after-load 'eglot (jarchive-mode 1)))

(use-package sbt-mode
  :ensure t
  :commands sbt-start sbt-command
  :config
  (setq sbt:program-options '("-Dsbt.supershell=false")))

;; Opt-in Metals v2: overrides the `scala-mode' entry registered above.
;; When `my-use-metals-v2' is nil (default) the v1 setup is untouched.
(when my-use-metals-v2
  (require 'lang-metals-v2))

;; --- Rust ---
(use-package rustic
  :ensure t
  :config
  (setq rustic-format-on-save nil
        rustic-lsp-client 'eglot)
  :custom
  (rustic-cargo-use-last-stored-arguments t))

;; --- Org (built-in; Org/org-roam setup lives in the Emacs Desktop) ---
(add-hook 'org-mode-hook #'visual-line-mode)

;; --- Markdown & Data Formats ---

(use-package markdown-mode
  :ensure t
  :mode ("README\\.md\\'" . gfm-mode)
  :init
  (setq markdown-command "pandoc"))

(use-package yaml-mode
  :ensure t)

(use-package yaml-pro
  :ensure t
  :hook (yaml-mode . yaml-pro-mode))

(use-package protobuf-mode
  :ensure t
  :mode ("\\.proto\\'" . protobuf-mode)
  :config
  (add-to-list 'auto-mode-alist '("\\.protobuf\\'" . protobuf-mode)))

;; ANTLR4
(setq auto-mode-alist (cons '("\\.g\\'" . antlr-mode) auto-mode-alist))
(setq auto-mode-alist (cons '("\\.g4\\'" . antlr-mode) auto-mode-alist))

(provide 'lang-prog)
;;; lang-prog.el ends here

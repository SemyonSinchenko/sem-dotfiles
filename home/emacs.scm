;;; home/emacs.scm — three Emacsen: IDE, Desktop, minimal.
;;;
;;; Each has its own Guix profile (sem/services/emacs.scm) instead of a
;;; shared elpa/ and `package-load-list'.  Package lists come from the
;;; use-package/require forms of the configs (/emacs: init.el +
;;; modules/core-* lang-* tools-*,
;;; desktop-init.el + modules/desktop-*, minimal-editor-init.el).
;;;
;;; Emacs is emacs-pgtk 31.1 (as on the host).  emacs-next-pgtk in the pin
;;; is already 32.0.50.

(define-module (home emacs)
  ;; (gnu packages emacs) must come before any reference to tree-sitter-*:
  ;; in the pin the tree-sitter module can't be loaded first
  ;; ("tree-sitter: unbound variable").
  #:use-module (gnu packages emacs)
  #:use-module (gnu packages)
  #:use-module (guix profiles)
  #:use-module (gnu services)
  #:use-module (sem packages emacs)
  #:use-module (sem packages binaries)
  #:use-module (sem packages apps)
  #:use-module (sem services emacs)
  #:export (%emacs
            %emacs-minimal-packages
            %emacs-ide-packages
            %emacs-desktop-packages
            emacs-minimal-profile
            emacs-ide-profile
            emacs-desktop-profile
            %emacs-services))

(define %emacs emacs-pgtk)

(define %common
  (list %emacs emacs-sem-guix-package))

(define %emacs-minimal-packages
  ;; minimal-editor-init.el: daemon for EDITOR/ec, default socket.
  (append
   (specifications->packages
    '("emacs-vertico" "emacs-consult" "emacs-catppuccin-theme"
      "emacs-ace-window" "emacs-yasnippet" "emacs-csv-mode"
      "tree-sitter-rust"))
   (list emacs-wakatime-mode emacs-rainbow-csv)))

(define %emacs-ide-packages
  ;; my-ide-packages from modules/core-package.el (+ tree-sitter grammars
  ;; instead of treesit-install-language-grammar).
  (append
   (specifications->packages
    '("emacs-vertico" "emacs-marginalia" "emacs-orderless"
      "emacs-consult" "emacs-embark" "emacs-yasnippet"
      "emacs-yasnippet-snippets" "emacs-corfu" "emacs-kind-icon"
      "emacs-cape" "emacs-catppuccin-theme" "emacs-ace-window"
      "emacs-xclip" "xclip" "emacs-exec-path-from-shell" "emacs-magit"
      "emacs-rg" "emacs-projectile" "emacs-treesit-auto"
      "emacs-apheleia" "emacs-scala-mode" "emacs-jarchive"
      "emacs-sbt-mode" "emacs-rustic" "emacs-markdown-mode"
      "emacs-yaml-mode" "emacs-yaml-pro" "emacs-protobuf-mode"
      "tree-sitter-python" "tree-sitter-rust" "tree-sitter-scala"
      "tree-sitter-java" "tree-sitter-yaml" "tree-sitter-json"
      "tree-sitter-markdown" "tree-sitter-bash" "tree-sitter-toml"))
   (list emacs-yasnippet-capf emacs-dired-gitignore emacs-ghostel
         emacs-wakatime-mode emacs-visual-regexp-steroids
         emacs-eca emacs-python-mode)))

(define %emacs-desktop-packages
  ;; desktop-init.el + modules/desktop-*.el
  (append
   (specifications->packages
    '("emacs-ace-window" "emacs-agent-shell" "emacs-apheleia"
      "emacs-catppuccin-theme" "emacs-consult" "emacs-csv-mode"
      "emacs-difftastic" "emacs-dired-rsync"
      "emacs-dirvish" "emacs-elfeed" "emacs-elfeed-org"
      "emacs-elfeed-tube" "emacs-embark" "emacs-gptel"
      "emacs-hackernews" "emacs-lem" "emacs-magit"
      "emacs-marginalia" "emacs-nerd-icons" "emacs-nov"
      "emacs-orderless" "emacs-org-modern" "emacs-org-roam"
      "emacs-perspective" "emacs-popper" "emacs-sly" "emacs-telega"
      "emacs-transmission" "emacs-treemacs" "emacs-treemacs-extra"
      "emacs-vertico" "emacs-yaml-mode" "emacs-yaml-pro"
      "emacs-yasnippet" "wl-clipboard" "wtype" "mpv"))
   (list emacs-dashboard-next emacs-sem-secrets emacs-bluesky emacs-browser-gt emacs-dired-gitignore
         emacs-ghostel emacs-lexicon-org emacs-listen
         emacs-markdown-modern emacs-pomm emacs-rainbow-csv
         emacs-reddigg emacs-dbx emacs-org-roam-lbug
         emacs-emureader emacs-dsh-emacs lbug-cli-bin jdtls-bin
         databricks-cli-bin claude-agent-acp)))

(define (make-profile name packages server)
  (emacs-profile
    (name name)
    (manifest (packages->manifest (append %common packages)))
    (server-name server)))

(define emacs-minimal-profile
  (make-profile "minimal" %emacs-minimal-packages "server"))
(define emacs-ide-profile
  (make-profile "ide" %emacs-ide-packages #f))
(define emacs-desktop-profile
  (make-profile "desktop" %emacs-desktop-packages "desktop"))

(define %emacs-services
  (list (service home-emacs-profiles-service-type
                 (home-emacs-profiles-configuration
                  (profiles (list emacs-minimal-profile
                                  emacs-ide-profile
                                  emacs-desktop-profile))
                  (default "ide")))))

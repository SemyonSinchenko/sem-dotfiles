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
  #:use-module (gnu home services)
  #:use-module (guix gexp)
  #:use-module ((gnu packages sqlite) #:select (sqlite))
  #:use-module ((gnu packages rsync) #:select (rsync))
  #:use-module (sem packages emacs)
  #:use-module (sem packages binaries)
  #:use-module (sem packages apps)
  #:use-module ((sem packages devtools) #:select (sem-aws-session))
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
   (list emacs-rainbow-csv)))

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
      ;; markdown-command (preview/export of Markdown)
      "pandoc"
      "emacs-yaml-mode" "emacs-yaml-pro" "emacs-protobuf-mode"
      "tree-sitter-python" "tree-sitter-rust" "tree-sitter-scala"
      "tree-sitter-java" "tree-sitter-yaml" "tree-sitter-json"
      "tree-sitter-markdown" "tree-sitter-bash" "tree-sitter-toml"))
   (list emacs-yasnippet-capf emacs-dired-gitignore emacs-ghostel
         emacs-visual-regexp-steroids
         ;; eca-bin: the ECA server eca-emacs runs (no download)
         emacs-eca eca-bin emacs-python-mode
         ;; Scala/Java language server (eglot); v2 only
         metals-v2)))

(define %emacs-desktop-packages
  ;; desktop-init.el + modules/desktop-*.el
  (append
   (specifications->packages
    '("emacs-ace-window" "emacs-apheleia"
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
      "emacs-yasnippet" "wl-clipboard" "wtype" "mpv"
      ;; markdown-modern renders through the markdown and markdown-inline
      ;; tree-sitter grammars (both are in this package)
      "tree-sitter-markdown"
      ;; dirvish previews: video thumbnails, media info, images, PDF pages
      "ffmpegthumbnailer" "mediainfo" "imagemagick" "vips" "poppler"))
   (list emacs-dashboard-next emacs-sem-secrets
         ;; agent-shell (and its acp, shell-maker) at the upstream release
         emacs-agent-shell-latest
         emacs-bluesky emacs-browser-gt emacs-dired-gitignore
         emacs-ghostel emacs-lexicon-org emacs-listen
         emacs-markdown-modern emacs-pomm emacs-rainbow-csv
         emacs-reddigg emacs-dbx emacs-org-roam-lbug
         emacs-emureader emacs-dsh-emacs lbug-cli-bin jdtls-bin
         databricks-cli-bin claude-agent-acp
         ;; C-c b u/k/L (desktop-aws-session)
         sem-aws-session)))

(define* (make-profile name packages server #:optional (arguments '()))
  (emacs-profile
    (name name)
    (manifest (packages->manifest (append %common packages)))
    (server-name server)
    (arguments arguments)))

(define emacs-minimal-profile
  (make-profile "minimal" %emacs-minimal-packages "server"))
;; Only the minimal Emacs is a daemon (systemd user unit, home/services.scm).
;; IDE and Desktop are plain sessions: LSP servers of a long-lived daemon
;; pile up (Metals/Bloop for Spark alone takes 5-6 GB), and the Desktop
;; exists once.  The IDE reads ~/.emacs.d/init.el (and early-init.el, which
;; moves the state to ~/.local/share/emacs); the Desktop has its own init
;; file and skips early-init (-q), so it gets the state directory directly.
(define emacs-ide-profile
  (make-profile "ide" %emacs-ide-packages #f))
(define emacs-desktop-profile
  (make-profile "desktop" %emacs-desktop-packages #f
                '("-q" "--init-directory=${XDG_DATA_HOME:-$HOME/.local/share}/emacs"
                  "--load" "$HOME/.emacs.d/desktop-init.el")))

(define %emacs-backup
  ;; Daily copy of the Emacs state that git cannot restore (AI chats and
  ;; memory, feeds, bookmarks, game saves) into the Nextcloud folder.  An
  ;; allowlist: caches, histories and login tokens (lem.plstore,
  ;; hackernews) stay local.  SQLite databases are copied with .backup, which
  ;; is consistent while Emacs has them open.  Run by
  ;; emacs-backup.timer (home/services.scm).
  (mixed-text-file "sem-emacs-backup"
                   "#!/bin/sh\n"
                   "set -eu\n"
                   "src=${XDG_DATA_HOME:-$HOME/.local/share}/emacs\n"
                   "dst=$HOME/Nextcloud/Backup/emacs\n"
                   "[ -d \"$src\" ] || exit 0\n"
                   "if [ ! -d \"$HOME/Nextcloud\" ]; then\n"
                   "  echo \"no ~/Nextcloud: backup skipped\" >&2; exit 0\n"
                   "fi\n"
                   "mkdir -p \"$dst\"\n"
                   "for db in ai-chats.db; do\n"
                   "  [ -f \"$src/$db\" ] || continue\n"
                   "  " sqlite "/bin/sqlite3 \"$src/$db\" \".backup '$dst/$db.tmp'\"\n"
                   "  mv -f \"$dst/$db.tmp\" \"$dst/$db\"\n"
                   "done\n"
                   "for f in ai-memory.org custom.el bookmarks nov-places; do\n"
                   "  if [ -f \"$src/$f\" ]; then cp -p \"$src/$f\" \"$dst/$f\"; fi\n"
                   "done\n"
                   "for d in ai-sessions ai-attachments elfeed roguelike; do\n"
                   "  if [ -d \"$src/$d\" ]; then " rsync "/bin/rsync -a \"$src/$d/\" \"$dst/$d/\"; fi\n"
                   "done\n"
                   "echo \"emacs state copied to $dst\"\n"))

(define %emacs-services
  (list (simple-service 'emacs-backup home-files-service-type
                        `((".local/libexec/sem-emacs-backup"
                           ,(computed-file "sem-emacs-backup"
                                           #~(begin
                                               (copy-file #$%emacs-backup #$output)
                                               (chmod #$output #o555))))))
        (service home-emacs-profiles-service-type
                 (home-emacs-profiles-configuration
                  (profiles (list emacs-minimal-profile
                                  emacs-ide-profile
                                  emacs-desktop-profile))
                  (default "ide")))))

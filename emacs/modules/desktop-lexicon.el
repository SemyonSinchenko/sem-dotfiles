;;; desktop-lexicon.el --- Lexicon CLI text transforms for org -*- lexical-binding: t; -*-

;;; Commentary:
;; Local AI text transforms via lexicon-cli: region is replaced
;; with an smerge conflict
;; (top = original, bottom = AI result).  Keys live under the C-c l
;; prefix (see modules/desktop-keys.el).  lexicon-org comes from the
;; Guix Emacs profile (emacs-lexicon-org); `my-desktop-lexicon-dir'
;; points at a development checkout instead.  lexicon-cli comes from
;; the Guix home profile.

;;; Code:

(require 'desktop-config-defs)

(let ((dir (and my-desktop-lexicon-dir
                (expand-file-name my-desktop-lexicon-dir))))
  (cond
   ((and dir (not (file-directory-p dir)))
    (my-desktop--warn
     "lexicon: %s not found; AI text transforms (C-c l ...) are \
disabled. Fix my-desktop-lexicon-dir or set it to nil to use \
the Guix package" dir))
   ((and (not dir) (not (locate-library "lexicon-org")))
    (my-desktop--warn
     "lexicon: lexicon-org is not on the load-path (emacs-lexicon-org \
of the Guix Emacs profile); AI text transforms (C-c l ...) are \
disabled"))
   (t
    ;; Force the bundled (llama.cpp) backend: local, no Ollama
    ;; needed.  Nil keeps the lexicon-cli default.  Set before first
    ;; use; the CLI reads the environment of the Emacs process.
    (when my-desktop-lexicon-inference
      (setenv "LEXICON_INFERENCE" my-desktop-lexicon-inference))
    (use-package lexicon-org
      :ensure nil                    ; Guix package or a checkout
      :defer t
      :init
      (when dir (add-to-list 'load-path dir))
      :config
      (when my-desktop-lexicon-model
        (setq lexicon-org-model my-desktop-lexicon-model))
      :commands (lexicon-org-transform
                 lexicon-org-transform-prompt
                 lexicon-org-download
                 lexicon-org-status
                 lexicon-org-remove-last)))))

(provide 'desktop-lexicon)
;;; desktop-lexicon.el ends here

;;; desktop-fm-commander.el --- Two-pane Dired commander on C-x d -*- lexical-binding: t; -*-

;;; Commentary:
;; A Midnight Commander-like layout made of plain Dired (or dirvish)
;; buffers: two panes side by side, Lynx-style arrows (right opens,
;; left goes up), SPC marks with a check mark, and a key bar in a
;; bottom side window that lists the pane keys.
;;
;; Only the windows opened by `my-fm-commander' (C-x d) are panes:
;; each carries the window parameter `my-fm-commander', and
;; `my-fm-commander-mode' follows whatever Dired buffer such a window
;; shows.  Dired buffers opened anywhere else (by packages, dired-jump,
;; find-file on a directory) keep the stock Dired keys.
;;
;; Copy / move target the other pane through `dired-dwim-target'.

;;; Code:

(require 'cl-lib)
(require 'dired)
(require 'desktop-config-defs)

(declare-function my-dired-find-file "desktop-fm" ())
(declare-function my-dired-toggle-hidden "desktop-fm" ())
(declare-function dired-omit-mode "dired-x" (&optional arg))

(defgroup my-fm-commander nil
  "Two-pane Dired commander."
  :group 'my-desktop)

(defface my-fm-commander-mark
  '((t :inherit (success bold)))
  "Face of the check mark drawn over Dired's `*' mark in the panes."
  :group 'my-fm-commander)

(defface my-fm-commander-keybar-key
  '((t :inherit help-key-binding))
  "Face of the keys in the key bar."
  :group 'my-fm-commander)

(defconst my-fm-commander--keybar-buffer " *fm-commander keys*"
  "Name of the key bar buffer.")

;; ------------------------------------------------------------------
;; Commands
;; ------------------------------------------------------------------

(defun my-fm-commander--windows (&optional frame)
  "Live pane windows of FRAME (default: the selected frame), left first."
  (sort (cl-remove-if-not (lambda (w) (window-parameter w 'my-fm-commander))
                          (window-list frame 'nomini))
        (lambda (a b) (< (car (window-edges a)) (car (window-edges b))))))

(defun my-fm-commander--pane-p (&optional window)
  "Non-nil when WINDOW (default: selected) is a pane showing Dired."
  (let ((w (or window (selected-window))))
    (and (window-live-p w)
         (window-parameter w 'my-fm-commander)
         (with-current-buffer (window-buffer w)
           (derived-mode-p 'dired-mode)))))

(defvar my-fm-commander--last-right nil
  "Directory of the right pane when the commander was last closed.")

;;;###autoload
(defun my-fm-commander (&optional dir)
  "Open the two-pane commander on DIR (default: `default-directory').
The right pane shows the directory it had when the commander was last
closed, or the home directory.  With a prefix argument, ask for DIR.
If the selected frame already has panes, select the left one instead.
\\`q' in a pane closes the commander and restores the previous window
layout."
  (interactive
   (list (when current-prefix-arg
           (read-directory-name "Commander directory: " nil nil t))))
  (let ((panes (my-fm-commander--windows)))
    (if (and panes (not dir))
        (select-window (car panes))
      (when panes (my-fm-commander-quit))
      (let* ((left-dir (file-name-as-directory
                        (expand-file-name (or dir default-directory))))
             (right-dir (if (and my-fm-commander--last-right
                                 (file-directory-p my-fm-commander--last-right))
                            my-fm-commander--last-right
                          ;; Not LEFT-DIR: one buffer in both panes
                          ;; would share its marks.
                          (expand-file-name "~/"))))
        (set-frame-parameter nil 'my-fm-commander-layout
                             (current-window-configuration))
        (delete-other-windows)
        (let* ((left (selected-window))
               (right (split-window-right)))
          (set-window-parameter left 'my-fm-commander 'left)
          (set-window-parameter right 'my-fm-commander 'right)
          (with-selected-window right (dired right-dir))
          (dired left-dir)
          (my-fm-commander--sync))))))

(defun my-fm-commander-quit ()
  "Close the commander and restore the window layout it replaced."
  (interactive)
  (let ((panes (my-fm-commander--windows))
        (layout (frame-parameter nil 'my-fm-commander-layout)))
    (when-let* ((right (cl-find 'right panes
                                :key (lambda (w)
                                       (window-parameter w 'my-fm-commander)))))
      (setq my-fm-commander--last-right
            (with-current-buffer (window-buffer right)
              (expand-file-name default-directory))))
    (dolist (w panes)
      (set-window-parameter w 'my-fm-commander nil))
    (set-frame-parameter nil 'my-fm-commander-layout nil)
    (my-fm-commander--sync)
    (when (window-configuration-p layout)
      (set-window-configuration layout))))

(defun my-fm-commander-open ()
  "Open the file or directory at point in this pane."
  (interactive)
  (if (fboundp 'my-dired-find-file)
      (my-dired-find-file)
    (dired-find-file))
  (my-fm-commander--sync))

(defun my-fm-commander-up ()
  "Show the parent directory in this pane, point on the one we left."
  (interactive)
  (dired-up-directory)
  (my-fm-commander--sync))

(defun my-fm-commander-toggle-mark ()
  "Mark or unmark the file at point, then move to the next line."
  (interactive)
  (cond
   ((not (dired-get-filename nil t)) (dired-next-line 1))
   ((eq (char-after (line-beginning-position)) dired-marker-char)
    (dired-unmark 1))
   (t (dired-mark 1))))

(defun my-fm-commander-other-pane ()
  "Select the other pane."
  (interactive)
  (when-let* ((other (cl-find (selected-window) (my-fm-commander--windows)
                              :test-not #'eq)))
    (select-window other)))

(defun my-fm-commander-same-dir ()
  "Show this pane's directory in the other pane too."
  (interactive)
  (let ((dir default-directory))
    (when-let* ((other (cl-find (selected-window) (my-fm-commander--windows)
                                :test-not #'eq)))
      (with-selected-window other (dired dir))
      (my-fm-commander--sync))))

(defun my-fm-commander-toggle-hidden ()
  "Show or hide dotfiles in this pane."
  (interactive)
  (if (fboundp 'my-dired-toggle-hidden)
      (my-dired-toggle-hidden)
    (require 'dired-x)
    (dired-omit-mode 'toggle)))

(defun my-fm-commander-help ()
  "Describe every key of the panes."
  (interactive)
  (describe-keymap 'my-fm-commander-mode-map))

;; ------------------------------------------------------------------
;; Keys
;; ------------------------------------------------------------------

(defconst my-fm-commander-keys
  '(("<right>" "→" my-fm-commander-open "Open")
    ("<left>" "←" my-fm-commander-up "Up")
    ("SPC" "SPC" my-fm-commander-toggle-mark "Mark")
    ("TAB" "TAB" my-fm-commander-other-pane "Other")
    ("v" "v" dired-view-file "View")
    ("e" "e" dired-find-file "Edit")
    ("c" "c" dired-do-copy "Copy")
    ("r" "r" dired-do-rename "Move")
    ("d" "d" dired-do-delete "Delete")
    ("+" "+" dired-create-directory "Mkdir")
    ("*" "*" dired-toggle-marks "Invert")
    ("U" "U" dired-unmark-all-marks "Unmark")
    ("=" "=" my-fm-commander-same-dir "Same dir")
    ("." "." my-fm-commander-toggle-hidden "Hidden")
    ("s" "s" dired-sort-toggle-or-edit "Sort")
    ("g" "g" revert-buffer "Refresh")
    ("!" "!" dired-do-shell-command "Shell")
    ("?" "?" my-fm-commander-help "Help")
    ("q" "q" my-fm-commander-quit "Quit"))
  "Pane keys: (KEY LABEL-KEY COMMAND LABEL).
The key bar shows LABEL-KEY and LABEL in this order.")

(defvar my-fm-commander-mode-map
  (let ((map (make-sparse-keymap)))
    (pcase-dolist (`(,key ,_ ,cmd ,_) my-fm-commander-keys)
      (define-key map (kbd key) cmd))
    (define-key map (kbd "<insert>") #'my-fm-commander-toggle-mark)
    ;; RET and ^ keep their usual meaning, but stay in the commander.
    (define-key map [remap dired-find-file] #'my-fm-commander-open)
    (define-key map [remap my-dired-find-file] #'my-fm-commander-open)
    (define-key map [remap dired-up-directory] #'my-fm-commander-up)
    map)
  "Keymap of `my-fm-commander-mode', built from `my-fm-commander-keys'.")

;; ------------------------------------------------------------------
;; Check marks
;; ------------------------------------------------------------------

(defun my-fm-commander--mark-keywords ()
  "Font-lock keywords drawing a check mark over the `*' mark."
  `((,(concat "^" (regexp-quote (char-to-string dired-marker-char)))
     (0 '(face my-fm-commander-mark display "✓") prepend))))

(define-minor-mode my-fm-commander-mode
  "Keys and check marks of a commander pane.
Turned on and off by the panes themselves (see `my-fm-commander');
not meant to be called by hand."
  :lighter " Cmdr"
  :keymap my-fm-commander-mode-map
  (if my-fm-commander-mode
      (progn
        (setq-local font-lock-extra-managed-props
                    (cl-adjoin 'display font-lock-extra-managed-props))
        (font-lock-add-keywords nil (my-fm-commander--mark-keywords) 'append))
    (font-lock-remove-keywords nil (my-fm-commander--mark-keywords)))
  (when font-lock-mode
    (font-lock-flush)))

;; ------------------------------------------------------------------
;; Key bar
;; ------------------------------------------------------------------

(defun my-fm-commander--keybar-text (width)
  "Key bar text wrapped at WIDTH columns."
  (let ((lines nil) (line ""))
    (pcase-dolist (`(,_ ,key ,cmd ,label) my-fm-commander-keys)
      (when (fboundp cmd)
        (let ((item (concat (propertize key 'face 'my-fm-commander-keybar-key)
                            " " label)))
          (if (and (> (length line) 0)
                   (> (+ (string-width line) 2 (string-width item)) width))
              (progn (push line lines) (setq line item))
            (setq line (if (> (length line) 0) (concat line "  " item) item))))))
    (push line lines)
    (mapconcat #'identity (nreverse lines) "\n")))

(defun my-fm-commander--keybar-fit (window)
  "Shrink WINDOW to its text lines.
Plain `fit-window-to-buffer' stops at `window-min-height' (4 lines by
default), which leaves blank lines under a one-line bar."
  (let ((window-min-height 1))
    (fit-window-to-buffer window nil 1)))

(defun my-fm-commander--keybar-show (frame)
  "Show the key bar at the bottom of FRAME."
  (let* ((buf (get-buffer-create my-fm-commander--keybar-buffer))
         (width (max 20 (1- (frame-width frame)))))
    (with-current-buffer buf
      (unless (equal width (bound-and-true-p my-fm-commander--keybar-width))
        (let ((inhibit-read-only t))
          (erase-buffer)
          (insert (my-fm-commander--keybar-text width)))
        (setq-local my-fm-commander--keybar-width width)
        (setq-local mode-line-format nil
                    cursor-type nil
                    buffer-read-only t)))
    (unless (get-buffer-window buf frame)
      (with-selected-frame frame
        (display-buffer-in-side-window
         buf '((side . bottom) (slot . 1)
               (window-height . my-fm-commander--keybar-fit)
               (preserve-size . (nil . t))
               (window-parameters (no-other-window . t)
                                  (no-delete-other-windows . t))))))))

(defun my-fm-commander--keybar-hide (frame)
  "Remove the key bar from FRAME."
  (when-let* ((buf (get-buffer my-fm-commander--keybar-buffer)))
    (dolist (w (get-buffer-window-list buf nil frame))
      (when (window-live-p w)
        (delete-window w)))))

;; ------------------------------------------------------------------
;; Sync: mode follows the pane windows, key bar follows the selection
;; ------------------------------------------------------------------

(defvar my-fm-commander--buffers nil
  "Buffers in `my-fm-commander-mode' after the last sync.")

(defun my-fm-commander--sync (&optional _frame-or-window)
  "Turn the pane mode and the key bar on or off to match the windows.
Runs from `window-buffer-change-functions' and
`window-selection-change-functions', and after pane commands."
  (let ((in-panes nil))
    (dolist (frame (frame-list))
      (dolist (w (my-fm-commander--windows frame))
        (when (my-fm-commander--pane-p w)
          (push (window-buffer w) in-panes)))
      ;; The minibuffer keeps the bar of the window it was called from.
      (let ((sel (frame-selected-window frame)))
        (when (window-minibuffer-p sel)
          (setq sel (and (eq frame (selected-frame))
                         (minibuffer-selected-window))))
        (cond
         ((and sel (my-fm-commander--pane-p sel))
          (my-fm-commander--keybar-show frame))
         ((and (null sel) (my-fm-commander--windows frame)))
         (t (my-fm-commander--keybar-hide frame)))))
    (dolist (buf (cl-union in-panes my-fm-commander--buffers))
      (when (buffer-live-p buf)
        (with-current-buffer buf
          (cond
           ((and (memq buf in-panes) (not my-fm-commander-mode))
            (my-fm-commander-mode 1))
           ((and my-fm-commander-mode (not (memq buf in-panes)))
            (my-fm-commander-mode -1))))))
    (setq my-fm-commander--buffers (delete-dups in-panes))))

(add-hook 'window-buffer-change-functions #'my-fm-commander--sync)
(add-hook 'window-selection-change-functions #'my-fm-commander--sync)

(provide 'desktop-fm-commander)
;;; desktop-fm-commander.el ends here

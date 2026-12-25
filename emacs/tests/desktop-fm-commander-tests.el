;;; desktop-fm-commander-tests.el --- ERT tests of desktop-fm-commander -*- lexical-binding: t; -*-

;;; Commentary:
;; Runs in batch on temporary directories.  The dirvish test runs only
;; when dirvish is on the load path (add -L <dirvish dir>).
;;
;;   emacs --batch -L modules -l ert -l tests/desktop-fm-commander-tests.el \
;;         -f ert-run-tests-batch-and-exit

;;; Code:

(require 'ert)
(require 'cl-lib)

(setq native-comp-enable-subr-trampolines nil)

(add-to-list 'load-path
             (expand-file-name "../modules"
                               (file-name-directory
                                (or load-file-name buffer-file-name))))
(require 'desktop-fm-commander)

(defmacro my-fm-commander-test--with-tree (dir &rest body)
  "Run BODY with DIR bound to a temp tree: sub/, sub/inner.txt, a.txt."
  (declare (indent 1))
  `(let* ((,dir (file-name-as-directory (make-temp-file "fm-commander" t)))
          (dired-kill-when-opening-new-dired-buffer t)
          (dired-dwim-target t)
          (my-fm-commander--last-right nil))
     (make-directory (expand-file-name "sub" ,dir))
     (write-region "x" nil (expand-file-name "sub/inner.txt" ,dir))
     (write-region "x" nil (expand-file-name "a.txt" ,dir))
     (unwind-protect
         (progn (delete-other-windows) ,@body)
       (ignore-errors (my-fm-commander-quit))
       (delete-other-windows)
       (dolist (b (buffer-list))
         (with-current-buffer b
           (when (derived-mode-p 'dired-mode) (kill-buffer b))))
       (delete-directory ,dir t))))

(defun my-fm-commander-test--goto (name)
  "Move point to the line of NAME in this Dired buffer."
  (goto-char (point-min))
  (should (dired-goto-file (expand-file-name name default-directory))))

(defun my-fm-commander-test--keybar-window ()
  (get-buffer-window my-fm-commander--keybar-buffer))

(ert-deftest my-fm-commander-test-keybar-text ()
  (let ((text (my-fm-commander--keybar-text 40)))
    (should (string-match-p "c Copy" text))
    (should (string-match-p "q Quit" text))
    (should (string-match-p "→ Open" text))
    (dolist (line (split-string text "\n"))
      (should (<= (string-width line) 40)))))

(ert-deftest my-fm-commander-test-open-and-quit ()
  (my-fm-commander-test--with-tree dir
    (let ((before (current-buffer))
          (plain (dired-noselect (expand-file-name "sub" dir))))
      (my-fm-commander dir)
      (let ((panes (my-fm-commander--windows)))
        (should (= 2 (length panes)))
        (should (eq (selected-window) (car panes)))
        (dolist (w panes)
          (with-current-buffer (window-buffer w)
            (should my-fm-commander-mode)))
        (with-current-buffer (window-buffer (car panes))
          (should (equal dir default-directory)))
        ;; The first right pane is home; later, the last right directory.
        (with-current-buffer (window-buffer (cadr panes))
          (should (equal (expand-file-name "~/")
                         (expand-file-name default-directory)))))
      (should (my-fm-commander-test--keybar-window))
      ;; The bar is exactly as tall as its text, with no blank lines.
      (let ((w (my-fm-commander-test--keybar-window)))
        (should (= (window-total-height w)
                   (with-current-buffer (window-buffer w)
                     (count-lines (point-min) (point-max))))))
      ;; A Dired buffer opened outside the panes keeps stock Dired.
      (with-current-buffer plain (should-not my-fm-commander-mode))
      ;; Pane keys, and RET still opens inside the commander.
      (should (eq 'dired-do-copy (key-binding "c")))
      (should (eq 'my-fm-commander-open (key-binding (kbd "<right>"))))
      (should (eq 'my-fm-commander-open (key-binding (kbd "RET"))))
      ;; C-x d again just selects the left pane.
      (select-window (cadr (my-fm-commander--windows)))
      (my-fm-commander)
      (should (eq (selected-window) (car (my-fm-commander--windows))))
      (my-fm-commander-quit)
      (should (= 1 (length (window-list nil 'nomini))))
      (should-not (my-fm-commander--windows))
      (should-not (my-fm-commander-test--keybar-window))
      (should (eq before (current-buffer)))
      (dolist (b (buffer-list))
        (with-current-buffer b (should-not my-fm-commander-mode)))
      (should (equal (expand-file-name "~/") my-fm-commander--last-right))
      (setq my-fm-commander--last-right (expand-file-name "sub/" dir))
      (my-fm-commander dir)
      (with-current-buffer (window-buffer (cadr (my-fm-commander--windows)))
        (should (equal (expand-file-name "sub/" dir) default-directory))))))

(ert-deftest my-fm-commander-test-navigation ()
  (my-fm-commander-test--with-tree dir
    ;; Both panes on DIR: one buffer in two windows.
    (setq my-fm-commander--last-right dir)
    (my-fm-commander dir)
    (my-fm-commander-test--goto "sub")
    (my-fm-commander-open)
    (should (equal (expand-file-name "sub/" dir) default-directory))
    (should my-fm-commander-mode)
    (should (memq (selected-window) (my-fm-commander--windows)))
    (my-fm-commander-up)
    (should (equal dir default-directory))
    (should my-fm-commander-mode)
    (should (equal (expand-file-name "sub" dir) (dired-get-filename nil t)))
    ;; The right pane still shows DIR: dired did not kill its buffer.
    (with-current-buffer (window-buffer (cadr (my-fm-commander--windows)))
      (should (equal dir default-directory)))
    ;; Other pane, and = copies the directory over.
    (my-fm-commander-test--goto "sub")
    (my-fm-commander-open)
    (my-fm-commander-same-dir)
    (my-fm-commander-other-pane)
    (should (eq (selected-window) (cadr (my-fm-commander--windows))))
    (should (equal (expand-file-name "sub/" dir) default-directory))
    (should my-fm-commander-mode)))

(ert-deftest my-fm-commander-test-mark ()
  (my-fm-commander-test--with-tree dir
    (my-fm-commander dir)
    (font-lock-mode 1)
    (my-fm-commander-test--goto "a.txt")
    (my-fm-commander-toggle-mark)
    (should (equal (list (expand-file-name "a.txt" dir))
                   (dired-get-marked-files nil nil nil nil)))
    (font-lock-ensure)
    (my-fm-commander-test--goto "a.txt")
    (should (equal "✓" (get-text-property (line-beginning-position) 'display)))
    (my-fm-commander-toggle-mark)
    (my-fm-commander-test--goto "a.txt")
    (should (eq ?\s (char-after (line-beginning-position))))
    (font-lock-ensure)
    (should-not (get-text-property (line-beginning-position) 'display))))

(ert-deftest my-fm-commander-test-dirvish ()
  (skip-unless (locate-library "dirvish"))
  (require 'dirvish)
  (dirvish-override-dired-mode 1)
  (unwind-protect
      (my-fm-commander-test--with-tree dir
        (my-fm-commander dir)
        (should (= 2 (length (my-fm-commander--windows))))
        (should my-fm-commander-mode)
        (should (eq 'dired-do-copy (key-binding "c")))
        (should (eq 'my-fm-commander-open (key-binding (kbd "<right>"))))
        (my-fm-commander-test--goto "sub")
        (my-fm-commander-open)
        (should (equal (expand-file-name "sub/" dir) default-directory))
        (should my-fm-commander-mode)
        (my-fm-commander-up)
        (should (equal dir default-directory))
        (should my-fm-commander-mode)
        (my-fm-commander-quit)
        (should-not (my-fm-commander--windows)))
    (dirvish-override-dired-mode -1)))

(provide 'desktop-fm-commander-tests)
;;; desktop-fm-commander-tests.el ends here

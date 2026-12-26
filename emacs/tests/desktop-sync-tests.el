;;; desktop-sync-tests.el --- ERT tests of the back-sync -*- lexical-binding: t; -*-

;;; Commentary:
;; rclone is stubbed: the "server" is a temp directory, lsjson returns
;; size + mtime without hashes (like the WebDAV remote).  Needs diff3.
;;
;;   emacs --batch -L modules -l ert -l tests/desktop-sync-tests.el \
;;         -f ert-run-tests-batch-and-exit

;;; Code:

(require 'ert)
(require 'cl-lib)

(setq native-comp-enable-subr-trampolines nil)

(add-to-list 'load-path
             (expand-file-name "../modules"
                               (file-name-directory
                                (or load-file-name buffer-file-name))))
(unless (fboundp 'my-desktop--warn)
  (defun my-desktop--warn (fmt &rest args)
    (apply #'message (concat "[desktop] " fmt) args)))
(require 'desktop-sync)

(defvar my-sync-test--server nil "Directory standing in for the remote.")
(defvar my-sync-test--pushes nil "Files uploaded during a test.")

(defun my-sync-test--server-state (file)
  "Hashless lsjson-like state of FILE on the fake server."
  (let ((path (expand-file-name file my-sync-test--server)))
    (if (file-exists-p path)
        (list :exists t
              :size (file-attribute-size (file-attributes path))
              :mtime (format-time-string
                      "%FT%T.%NZ"
                      (file-attribute-modification-time
                       (file-attributes path)) t))
      (list :exists nil))))

(defun my-sync-test--write (dir file text)
  (with-temp-file (expand-file-name file dir) (insert text)))

(defun my-sync-test--read (dir file)
  (with-temp-buffer
    (insert-file-contents (expand-file-name file dir))
    (buffer-string)))

(defmacro my-sync-test--with-env (&rest body)
  "Run BODY with a fake org dir, server and baseline DB."
  (declare (indent 0))
  `(let* ((root (make-temp-file "sync-test-" t))
          (my-desktop-org-dir (expand-file-name "org/" root))
          (my-sync-test--server (expand-file-name "server/" root))
          (my-desktop-backsync-db-file (expand-file-name "b.db" root))
          (my-desktop-backsync-files '("a.org"))
          (my-desktop-backsync-auto-merge t)
          (my-desktop-sync-jobs
           `((:name "t" :remote "fake:/" :local ,my-desktop-org-dir)))
          (my-sync-test--pushes nil)
          (my-sync--resolve-session nil))
     (make-directory my-desktop-org-dir t)
     (make-directory my-sync-test--server t)
     (cl-letf (((symbol-function 'my-desktop--require-bin)
                (lambda (&rest _) t))
               ((symbol-function 'my-sync--fetch-state)
                (lambda (cb)
                  (funcall cb (mapcar (lambda (f)
                                        (cons f (my-sync-test--server-state f)))
                                      my-desktop-backsync-files))))
               ((symbol-function 'my-sync--fetch-copies)
                (lambda (files cb)
                  (let ((tmp (make-temp-file "sync-copy-" t)))
                    (dolist (f files)
                      (copy-file (expand-file-name f my-sync-test--server)
                                 (expand-file-name f tmp)))
                    (funcall cb tmp))))
               ((symbol-function 'my-sync--upload)
                (lambda (file on-done _on-fail)
                  (push file my-sync-test--pushes)
                  (copy-file (my-sync--org-path file)
                             (expand-file-name file my-sync-test--server) t)
                  (funcall on-done (my-sync-test--server-state file)))))
       (unwind-protect (progn ,@body)
         (my-sync--resolve-abandon 'silent)
         (delete-directory root t)))))

(defun my-sync-test--pull (text)
  "Same TEXT on server and local, then the pull post-hook."
  (my-sync-test--write my-sync-test--server "a.org" text)
  (my-sync-test--write my-desktop-org-dir "a.org" text)
  (my-sync-pull-refresh-baseline))

(ert-deftest my-sync-test-push-after-pull ()
  "Regression: after a pull a local edit is pushed, not a conflict."
  (my-sync-test--with-env
    (my-sync-test--pull "* one\n")
    (my-sync-test--write my-desktop-org-dir "a.org" "* one\n* two\n")
    (my-sync-backsync)
    (should (equal my-sync-test--pushes '("a.org")))
    (should-not my-sync--resolve-session)
    (should (equal (my-sync-test--read my-sync-test--server "a.org")
                   "* one\n* two\n"))))

(ert-deftest my-sync-test-fast-forward ()
  "Local unchanged since the last sync: the server copy is taken."
  (my-sync-test--with-env
    (my-sync-test--pull "* one\n")
    (my-sync-test--write my-sync-test--server "a.org" "* one\n* phone\n")
    (my-sync-backsync)
    (should-not my-sync-test--pushes)
    (should (equal (my-sync-test--read my-desktop-org-dir "a.org")
                   "* one\n* phone\n"))))

(ert-deftest my-sync-test-clean-auto-merge ()
  "Both sides changed in different places: merged and pushed."
  (my-sync-test--with-env
    (my-sync-test--pull "* a\n* b\n* c\n* d\n")
    (my-sync-test--write my-sync-test--server "a.org" "* a\n* b\n* c\n* d\n* phone\n")
    (my-sync-test--write my-desktop-org-dir "a.org" "* b\n* c\n* d\n")
    (my-sync-backsync)
    (should (equal my-sync-test--pushes '("a.org")))
    (should-not my-sync--resolve-session)
    (should (equal (my-sync-test--read my-sync-test--server "a.org")
                   "* b\n* c\n* d\n* phone\n"))))

(ert-deftest my-sync-test-real-conflict ()
  "Same line changed on both sides: the resolution session opens."
  (my-sync-test--with-env
    (my-sync-test--pull "* a\n")
    (my-sync-test--write my-sync-test--server "a.org" "* server\n")
    (my-sync-test--write my-desktop-org-dir "a.org" "* local\n")
    (my-sync-backsync)
    (should-not my-sync-test--pushes)
    (should my-sync--resolve-session)
    (should (equal (my-sync-test--read my-desktop-org-dir "a.org")
                   "* local\n"))))

;; rclone keys: one wrapper call, reused by every rclone of the run.

(defun my-sync-test--fake-rclone (dir)
  "Write a fake rclone wrapper into DIR; it logs its calls to DIR/log."
  (let ((bin (expand-file-name "rclone" dir)))
    (with-temp-file bin
      (insert "#!/bin/sh\n"
              "log=\"$(dirname \"$0\")/log\"\n"
              "if [ \"$1\" = --sem-secrets-env ]; then\n"
              "  echo env >> \"$log\"\n"
              "  printf 'RCLONE_CONFIG_X_PASS=fakepw\\000SEM_SECRETS_FROM=rclone\\000'\n"
              "  exit 0\nfi\n"
              "echo \"$1 pass=$RCLONE_CONFIG_X_PASS from=$SEM_SECRETS_FROM\" >> \"$log\"\n"))
    (set-file-modes bin #o755)
    (expand-file-name "log" dir)))

(defun my-sync-test--wait (pred)
  (let ((n 0))
    (while (and (not (funcall pred)) (< (cl-incf n) 100))
      (accept-process-output nil 0.05))))

(ert-deftest my-sync-test-rclone-env-once ()
  (let* ((dir (make-temp-file "fake-rclone" t))
         (log (my-sync-test--fake-rclone dir))
         (exec-path (cons dir exec-path))
         (my-desktop-sync-secret-ttl 300)
         (done 0))
    (unwind-protect
        (progn
          (my-sync--rclone-env-forget)
          (dotimes (_ 2)
            (my-sync--with-rclone-env
             (lambda ()
               (set-process-sentinel
                (my-sync--start-rclone "t" nil "lsjson")
                (lambda (p _e)
                  (when (memq (process-status p) '(exit))
                    (cl-incf done)))))))
          (my-sync-test--wait (lambda () (= done 2)))
          (should (= done 2))
          (should (equal '("env"
                           "lsjson pass=fakepw from=rclone"
                           "lsjson pass=fakepw from=rclone")
                         (split-string (my-sync-test--read dir "log")
                                       "\n" t)))
          (should (member "RCLONE_CONFIG_X_PASS=fakepw" my-sync--rclone-env))
          (my-sync--rclone-env-forget)
          (should-not my-sync--rclone-env))
      (my-sync--rclone-env-forget)
      (delete-directory dir t))))

(ert-deftest my-sync-test-rclone-env-plain-rclone ()
  "A plain rclone (no wrapper) caches nothing; the run still goes on."
  (should-not (my-sync--parse-rclone-env "Error: unknown flag\n"))
  (let ((exec-path nil) (ran nil) (my-desktop-sync-secret-ttl 300))
    (my-sync--rclone-env-forget)
    (my-sync--with-rclone-env (lambda () (setq ran t)))
    (should ran)
    (should-not my-sync--rclone-env)))

(provide 'desktop-sync-tests)
;;; desktop-sync-tests.el ends here

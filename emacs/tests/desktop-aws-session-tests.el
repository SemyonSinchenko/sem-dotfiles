;;; desktop-aws-session-tests.el --- ERT tests of desktop-aws-session -*- lexical-binding: t; -*-

;;; Commentary:
;; `compilation-start' is stubbed; no sem-aws-session or AWS needed.
;;
;;   emacs --batch -L modules -l ert -l tests/desktop-aws-session-tests.el \
;;         -f ert-run-tests-batch-and-exit

;;; Code:

(require 'ert)
(require 'cl-lib)

(setq native-comp-enable-subr-trampolines nil)

(add-to-list 'load-path
             (expand-file-name "../modules"
                               (file-name-directory
                                (or load-file-name buffer-file-name))))
(require 'desktop-aws-session)

(ert-deftest my-aws-session-test-default-name ()
  (should (equal "lbug-bench" (my-aws-session--default-name "/home/x/LBug_Bench/")))
  (should (equal "a" (my-aws-session--default-name "/tmp/--a--")))
  (should (= 31 (length (my-aws-session--default-name
                         (concat "/tmp/" (make-string 40 ?a) "/"))))))

(ert-deftest my-aws-session-test-existing ()
  (let ((root (make-temp-file "aws-session" t)))
    (unwind-protect
        (progn
          (should-not (my-aws-session--existing root))
          (make-directory (expand-file-name ".aws-sessions" root))
          (write-region "{}" nil (expand-file-name ".aws-sessions/b1.json" root))
          (write-region "*" nil (expand-file-name ".aws-sessions/.gitignore" root))
          (should (equal '("b1") (my-aws-session--existing root))))
      (delete-directory root t))))

(ert-deftest my-aws-session-test-run ()
  (let* ((root (file-name-as-directory (make-temp-file "aws-session" t)))
         (wrappers (make-temp-file "wrappers" t))
         (my-desktop-aws-session-command "true")
         (my-desktop-aws-session-wrapper-dir wrappers)
         seen)
    (unwind-protect
        (cl-letf (((symbol-function 'compilation-start)
                   (lambda (command _mode name-fn)
                     (setq seen (list command default-directory (getenv "PATH")
                                      (funcall name-fn nil))))))
          (my-aws-session--run root "up" "b 1" "--disk" "40")
          (should (equal "true up b\\ 1 --disk 40" (nth 0 seen)))
          (should (equal root (nth 1 seen)))
          (should (string-prefix-p (concat wrappers path-separator) (nth 2 seen)))
          (should (equal "*aws-session up b 1 --disk 40*" (nth 3 seen))))
      (delete-directory root t)
      (delete-directory wrappers t))))

(ert-deftest my-aws-session-test-missing-command ()
  (let ((my-desktop-aws-session-command "no-such-sem-aws-session"))
    (should-error (my-aws-session--run "/tmp/" "list") :type 'user-error)))

(ert-deftest my-aws-session-test-up-args ()
  (let (seen)
    (cl-letf (((symbol-function 'my-aws-session--run)
               (lambda (_root &rest args) (setq seen args))))
      (my-aws-session-up "b1" "t3.micro" 10)
      (should (equal '("up" "b1" "--type" "t3.micro" "--disk" "10") seen))
      (my-aws-session-up "b1" "t3.micro" 10 '(4))
      (should (equal '("up" "b1" "--type" "t3.micro" "--disk" "10" "--running") seen)))))

;;; desktop-aws-session-tests.el ends here

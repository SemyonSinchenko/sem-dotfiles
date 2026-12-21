;;; sem/services/dconf.scm — selected dconf subtrees from dconf/*.ini.
;;;
;;; Each element is (subtree-path . file-like with a `dconf dump' output);
;;; on activation `dconf load <path> < file' runs: keys from the file are
;;; set, other keys in the subtree are left alone (as dconf load does).
;;; Subtrees with credentials (goa, keyring, gsconnect with keys) are not
;;; put in the repository; this is a rule for dconf/, not code.
;;; Rollback: `guix home roll-back' restores the old files, but values in
;;; the dconf database return only on the next activation of the old
;;; generation.  Without a dconf/D-Bus session (sandbox) commands are only
;;; printed.

(define-module (sem services dconf)
  #:use-module (gnu home services)
  #:use-module (gnu services)
  #:use-module (guix gexp)
  #:use-module (srfi srfi-1)
  #:export (home-dconf-service-type))

(define (dconf-activation branches)
  #~(let ((dconf (or (getenv "SEM_DCONF") "/usr/bin/dconf")))
      (for-each
       (lambda (branch)
         (let ((path (car branch)) (file (cdr branch)))
           (format #t "dconf: ~a load ~a < ~a~%" dconf path file)
           (if (and (file-exists? dconf) (getenv "DBUS_SESSION_BUS_ADDRESS"))
               (unless (zero? (system (string-append dconf " load " path
                                                     " < " file)))
                 (format #t "dconf: FAILED for ~a (continuing)~%" path))
               (format #t "dconf: (no dconf or D-Bus session, skipped)~%"))))
       (list #$@(map (lambda (b) #~(cons #$(car b) #$(cdr b))) branches)))))

(define home-dconf-service-type
  (service-type
   (name 'home-dconf)
   (extensions
    (list (service-extension home-activation-service-type dconf-activation)))
   (compose concatenate)
   (extend append)
   (default-value '())
   (description "Load selected dconf subtrees on activation.")))

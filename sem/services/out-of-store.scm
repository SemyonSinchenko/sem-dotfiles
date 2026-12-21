;;; sem/services/out-of-store.scm — symlinks to the working copy (outside
;;; the store).
;;;
;;; An analogue of mkOutOfStoreSymlink: on activation `guix home' creates
;;; ~/<target> -> <absolute path in the repository working copy>.  Files
;;; stay editable (git holds their history); the store doesn't see them.
;;;
;;; Rules (no own state):
;;; - target is already our symlink -> replace (new path) or keep;
;;; - target is a real file/directory -> do NOT touch it, rename it to
;;;   <target>.sem-backup-<time> and report (guix home does the same with
;;;   its own files);
;;; - source is missing -> warning, no symlink is created.
;;; `roll-back' re-runs activation of the old generation, so the symlink
;;; returns to its path (verified).  If the old generation had no such
;;; entry, the symlink stays: it points into the repository and breaks
;;; nothing; remove it by hand.

(define-module (sem services out-of-store)
  #:use-module (gnu home services)
  #:use-module (gnu services)
  #:use-module (guix gexp)
  #:use-module (srfi srfi-1)
  #:export (home-out-of-store-symlinks-service-type))

;; Value: list of pairs ("target relative to $HOME" . "absolute source").

(define (activation links)
  (with-imported-modules '((guix build utils))
   #~(let ()
      (let ((home (getenv "HOME")))
        (for-each
         (lambda (link)
           (let* ((target (string-append home "/" (car link)))
                  (source (cdr link))
                  (st     (false-if-exception (lstat target))))
             (cond
              ((not (file-exists? source))
               (format #t "out-of-store: ~a missing, ~a not created~%" source target))
              ((and st (eq? 'symlink (stat:type st))
                    (string=? (readlink target) source))
               #t)
              (else
               (when st
                 (if (eq? 'symlink (stat:type st))
                     (delete-file target)
                     (let ((backup (string-append target ".sem-backup-"
                                                  (number->string
                                                   (current-time)))))
                       (rename-file target backup)
                       (format #t "out-of-store: moved ~a to ~a~%" target backup))))
               ((@ (guix build utils) mkdir-p) (dirname target))
               (symlink source target)
               (format #t "out-of-store: ~a -> ~a~%" target source)))))
         '#$links)))))

(define home-out-of-store-symlinks-service-type
  (service-type
   (name 'home-out-of-store-symlinks)
   (extensions
    (list (service-extension home-activation-service-type activation)))
   (compose concatenate)
   (extend append)
   (default-value '())
   (description "Symlinks from $HOME to the repository working copy (outside
the store).")))

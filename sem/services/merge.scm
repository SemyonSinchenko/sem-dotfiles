;;; sem/services/merge.scm — configs that the application itself modifies.
;;;
;;; The "modified by the application" category: Nextcloud, JetBrains and
;;; ~/.claude.json write to their own files, so a (read-only) store symlink
;;; won't do.  The template sets the *required* keys; on activation they
;;; are merged into the live file, other keys and sections stay as they are.
;;; Re-activation is idempotent: if the keys are already set, the file is
;;; not changed.
;;;
;;; Formats: INI (Nextcloud nextcloud.cfg, Qt settings) and JSON (objects
;;; are merged recursively; arrays and scalars from the template replace
;;; live ones).  The service value is a list of (format target template)
;;; entries, where target is a path relative to $HOME and template is a
;;; Scheme alist (not a file).  In INI values a leading "~/" becomes $HOME/
;;; (for applications that need absolute paths):
;;;   (ini  ".config/Nextcloud/nextcloud.cfg"
;;;         (("General" ("optionalServerNotifications" . "false"))))
;;;   (json ".claude.json" (("autoUpdates" . #f)))

(define-module (sem services merge)
  #:use-module (gnu home services)
  #:use-module (gnu services)
  #:use-module (gnu packages guile)
  #:use-module (guix gexp)
  #:use-module (srfi srfi-1)
  #:export (home-merge-service-type))

;;; The merge code lives in a gexp (runs on the machine at activation).

(define %ini-merge
  #~(define (merge-ini-file file template)
      ;; TEMPLATE: ((section (key . value) ...) ...).  File lines are kept
      ;; as is (comments, order, foreign keys); only the values of template
      ;; keys change, missing keys are appended to the end of their
      ;; section, missing sections to the end of the file.
      (define (read-lines f)
        (if (file-exists? f)
            (call-with-input-file f
              (lambda (p)
                (let loop ((acc '()))
                  (let ((l ((@ (ice-9 rdelim) read-line) p)))
                    (if (eof-object? l) (reverse acc) (loop (cons l acc)))))))
            '()))
      (define section-rx (make-regexp "^\\[([^]]+)\\][ \t]*$"))
      (define key-rx (make-regexp "^([^=;#][^=]*?)[ \t]*=(.*)$"))
      (let* ((lines (read-lines file))
             (pending (map (lambda (s) (cons (car s) (cdr s))) template))
             (out '())
             (current #f))
        (define (emit l) (set! out (cons l out)))
        (define (flush-section!)
          ;; append missing keys of the current section
          (let ((rest (assoc current pending)))
            (when rest
              (for-each (lambda (kv) (emit (string-append (car kv) "=" (cdr kv))))
                        (cdr rest))
              (set! pending ((@ (srfi srfi-1) alist-delete) current pending)))))
        (for-each
         (lambda (l)
           (cond
            ((regexp-exec section-rx l)
             => (lambda (m)
                  (when current (flush-section!))
                  (set! current ((@ (ice-9 regex) match:substring) m 1))
                  (emit l)))
            ((and current (regexp-exec key-rx l))
             => (lambda (m)
                  (let* ((key ((@ (ice-9 regex) match:substring) m 1))
                         (sec (assoc current pending))
                         (kv  (and sec (assoc key (cdr sec)))))
                    (if kv
                        (begin
                          (emit (string-append key "=" (cdr kv)))
                          (set-cdr! sec ((@ (srfi srfi-1) alist-delete) key (cdr sec))))
                        (emit l)))))
            (else (emit l))))
         lines)
        (when current (flush-section!))
        (for-each (lambda (s)
                    (unless (null? (cdr s))
                      (unless (null? out) (emit ""))
                      (emit (string-append "[" (car s) "]"))
                      (for-each (lambda (kv)
                                  (emit (string-append (car kv) "=" (cdr kv))))
                                (cdr s))))
                  pending)
        (let ((new (string-join (reverse out) "\n" 'suffix)))
          (unless (and (file-exists? file)
                       (string=? new (call-with-input-file file
                                       (@ (ice-9 textual-ports) get-string-all))))
            ((@ (guix build utils) mkdir-p) (dirname file))
            (call-with-output-file file (lambda (p) (display new p)))
            (format #t "merge: updated ~a~%" file))))))

(define %json-merge
  #~(define (merge-json-file file template)
      ;; JSON via guile-json: objects (alists) are merged recursively.
      (define (merge live tmpl)
        (if (and (pair? live) (pair? tmpl) (pair? (car tmpl)))
            ((@ (srfi srfi-1) fold) (lambda (kv acc)
                    (let ((old (assoc (car kv) acc)))
                      (cons (cons (car kv)
                                  (if old (merge (cdr old) (cdr kv)) (cdr kv)))
                            ((@ (srfi srfi-1) alist-delete) (car kv) acc))))
                  live tmpl)
            tmpl))
      (let* ((live (if (file-exists? file)
                       (call-with-input-file file (@ (json) json->scm))
                       '()))
             (new  (merge live template)))
        (unless (equal? live new)
          ((@ (guix build utils) mkdir-p) (dirname file))
          (call-with-output-file file (lambda (p) ((@ (json) scm->json) new p #:pretty #t)))
          (format #t "merge: updated ~a~%" file)))))

(define (merge-activation entries)
  ;; The gexp is spliced into the let* body of the guix home activation
  ;; script (not at top level), so modules are referenced via
  ;; (@ module name).
  (with-extensions (list guile-json-4)
    (with-imported-modules '((guix build utils))
      #~(let ()
          #$%ini-merge
          #$%json-merge
          (let ((home (getenv "HOME")))
            (define (expand-home tmpl)
              ;; INI template with "~/..." values made absolute.
              (map (lambda (section)
                     (cons (car section)
                           (map (lambda (kv)
                                  (let ((v (cdr kv)))
                                    (cons (car kv)
                                          (if (string-prefix? "~/" v)
                                              (string-append home (substring v 1))
                                              v))))
                                (cdr section))))
                   tmpl))
            (for-each
             (lambda (e)
               (let ((kind (car e))
                     (file (string-append home "/" (cadr e)))
                     (tmpl (caddr e)))
                 (case kind
                   ((ini)  (merge-ini-file file (expand-home tmpl)))
                   ((json) (merge-json-file file tmpl)))))
             '#$entries))))))

(define home-merge-service-type
  (service-type
   (name 'home-merge)
   (extensions
    (list (service-extension home-activation-service-type merge-activation)))
   (compose concatenate)
   (extend append)
   (default-value '())
   (description "Merge the given keys into live configs (INI, JSON) on
activation, leaving everything else untouched.")))

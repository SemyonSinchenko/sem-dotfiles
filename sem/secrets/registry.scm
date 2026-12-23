;;; sem/secrets/registry.scm — reading the secrets registry (`read' only).
;;;
;;; The registry is secrets/registry.sexp: a sequence of forms
;;;   (secret NAME :key value :key value ...)
;;; The file is read ONLY with the `read' procedure (as data), never
;;; loaded or evaluated: `load', `eval', `primitive-load' are forbidden
;;; here.  The registry contains no secret values.
;;;
;;; The module is pure (Guile only): used by the generators
;;; (sem secrets generate), home/secrets.scm and the tests.

(define-module (sem secrets registry)
  #:use-module (ice-9 match)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-9)
  #:export (read-registry
            registry-file
            validate-registry
            secret?
            secret-name
            secret-props
            secret-ref
            secret-kind
            secret-status
            secret-consumers
            secret-alias-of
            secrets-for-consumer
            env-exports-for-consumer
            %kinds
            %statuses))

(define %kinds    '(env ssh-auth ssh-sign gpg file oauth-state))
(define %statuses '(live alias quarantine revoke eval))

(define-record-type <secret>
  (make-secret name props)
  secret?
  (name  secret-name)                   ;symbol
  (props secret-props))                 ;alist: key (symbol without colon) -> value

(define (keyword-symbol? x)
  (and (symbol? x)
       (let ((s (symbol->string x)))
         (and (> (string-length s) 1) (char=? (string-ref s 0) #\:)))))

(define (plist->alist name plist)
  (let loop ((l plist) (acc '()))
    ;; gulie:suppress unused-variable
    (match l
      (() (reverse acc))
      (((? keyword-symbol? k) v . rest)
       (loop rest (cons (cons (string->symbol
                               (substring (symbol->string k) 1))
                              v)
                        acc)))
      (_ (error "registry: bad property list for" name l)))))

(define (form->secret form)
  ;; gulie:suppress unused-variable
  (match form
    (('secret (? symbol? name) . plist)
     (make-secret name (plist->alist name plist)))
    (_ (error "registry: expected a (secret NAME ...) form:" form))))

(define registry-file
  (make-parameter
   (or (getenv "SEM_SECRETS_REGISTRY") "secrets/registry.sexp")))

(define* (read-registry #:optional (file (registry-file)))
  "List of <secret> from FILE.  `read' only."
  (call-with-input-file file
    (lambda (port)
      ;; Keys like :kind are read as plain symbols (by default Guile
      ;; keywords are only #:kind).
      (let loop ((acc '()))
        (let ((form (read port)))
          (if (eof-object? form)
              (reverse acc)
              (loop (cons (form->secret form) acc))))))))

(define* (secret-ref s key #:optional default)
  (let ((p (assq key (secret-props s))))
    (if p (cdr p) default)))

(define (secret-kind s)      (secret-ref s 'kind))
(define (secret-status s)    (secret-ref s 'status))
(define (secret-alias-of s)  (secret-ref s 'alias-of))
(define (secret-consumers s) (secret-ref s 'consumers '()))

(define (validate-registry secrets)
  "List of error strings (empty means the registry is valid)."
  (define names (map secret-name secrets))
  (append
   (filter-map (lambda (n)
                 (and (> (count (lambda (m) (eq? m n)) names) 1)
                      (format #f "~a: duplicate name" n)))
               (delete-duplicates names))
   (append-map
    (lambda (s)
      (let ((n (secret-name s)))
        (filter
         identity
         (list
          (and (not (memq (secret-kind s) %kinds))
               (format #f "~a: unknown :kind ~a" n (secret-kind s)))
          (and (not (memq (secret-status s) %statuses))
               (format #f "~a: unknown :status ~a" n (secret-status s)))
          (and (eq? (secret-status s) 'alias)
               (not (memq (secret-alias-of s) names))
               (format #f "~a: :alias-of ~a is not in the registry" n (secret-alias-of s)))
          (and (eq? (secret-status s) 'live)
               (memq (secret-kind s) '(env ssh-auth ssh-sign file))
               (not (secret-ref s 'vault))
               (format #f "~a: live without :vault" n))
          (let ((vault (secret-ref s 'vault)))
            (and (string? vault)
                 (not (vault-path? vault))
                 (format #f "~a: :vault ~s: use Group/title-in-lower-case or Group/ENV_NAME, no spaces"
                         n vault)))
          (let ((vault (secret-ref s 'vault)))
            (and (eq? (secret-kind s) 'env)
                 (string? vault)
                 (not (string-suffix? (string-append "/" (symbol->string n)) vault))
                 (format #f "~a: :vault ~s: an env entry is titled with the variable name (Group/service/~a)"
                         n vault n)))
          (and (not (list? (secret-consumers s)))
               (format #f "~a: :consumers is not a list" n))
          (let ((every (secret-ref s 'rotate-every)))
            (and every
                 (not (and (exact-integer? every) (positive? every)))
                 (format #f "~a: :rotate-every ~s: a positive number of days" n every)))
          (let ((rotated (secret-ref s 'rotated)))
            (and rotated
                 (not (eq? rotated 'unknown))
                 (not (iso-date? rotated))
                 (format #f "~a: :rotated ~s: use \"YYYY-MM-DD\" or unknown" n rotated)))
          (let ((expires (secret-ref s 'expires)))
            (and expires
                 (not (iso-date? expires))
                 (format #f "~a: :expires ~s: use \"YYYY-MM-DD\"" n expires)))))))
    secrets)))

(define (iso-date? x)
  "True if X is a \"YYYY-MM-DD\" string (the digits are not range-checked)."
  (and (string? x)
       (= (string-length x) 10)
       (every (lambda (i)
                (let ((c (string-ref x i)))
                  (if (memv i '(4 7)) (char=? c #\-) (char-numeric? c))))
              (iota 10))))

(define (vault-path? str)
  "True if STR is a KeePassXC entry path \"Group/.../title\": groups are
words joined by \"-\" (letters, digits, . _ + -), the title is lower case
(\"desktop-app-password\") or an environment variable name
(\"AWS_ACCESS_KEY_ID\")."
  (define (group? part)
    (and (not (string-null? part))
         (string-every (lambda (c)
                         (or (char-alphabetic? c) (char-numeric? c)
                             (memv c '(#\. #\_ #\+ #\-))))
                       part)))
  (define (title? part)
    (and (not (string-null? part))
         (or (string-every (lambda (c)
                             (or (char-lower-case? c) (char-numeric? c)
                                 (memv c '(#\. #\-))))
                           part)
             (string-every (lambda (c)
                             (or (char-upper-case? c) (char-numeric? c)
                                 (char=? c #\_)))
                           part))))
  (let ((parts (string-split str #\/)))
    (and (>= (length parts) 2)
         (every group? (drop-right parts 1))
         (title? (last parts)))))

(define (secrets-for-consumer secrets consumer)
  "Secrets with status live or alias that have CONSUMER in :consumers."
  (filter (lambda (s)
            (and (memq (secret-status s) '(live alias))
                 (memq consumer (secret-consumers s))))
          secrets))

(define (env-exports-for-consumer secrets consumer)
  "List of (VARIABLE . vault-path) for the consumer's env secrets.
An alias yields the value of its :alias-of under its own name."
  (filter-map
   (lambda (s)
     (and (eq? (secret-kind s) 'env)
          (if (eq? (secret-status s) 'alias)
              (let ((target (find (lambda (t) (eq? (secret-name t)
                                                  (secret-alias-of s)))
                                  secrets)))
                (and target (eq? (secret-status target) 'live)
                     (cons (symbol->string (secret-name s))
                           (secret-ref target 'vault))))
              (cons (symbol->string (secret-name s))
                    (secret-ref s 'vault)))))
   (secrets-for-consumer secrets consumer)))

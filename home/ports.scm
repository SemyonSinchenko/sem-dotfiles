;;; home/ports.scm — the registry of taken host ports (home/ports.sexp).
;;;
;;; The file is read with `read', never evaluated; its keys (:name) read as
;;; symbols that start with a colon.  Duplicate ports or
;;; names stop the build.

(define-module (home ports)
  #:use-module (ice-9 match)
  #:use-module (srfi srfi-1)
  #:export (%host-ports
            host-port
            host-port-ref))

(define %file
  (search-path %load-path "home/ports.sexp"))

(define (read-ports file)
  (call-with-input-file file
    (lambda (port)
      (let loop ((acc '()))
        ;; gulie:suppress unused-variable
        (match (read port)
          ((? eof-object?) (reverse acc))
          (('port (? integer? number) . (? list? plist))
           (loop (cons (cons number plist) acc)))
          (form (error "home/ports.sexp: not a port form:" form)))))))

(define (plist-ref plist key)
  ;; gulie:suppress unused-variable
  (match (memq key plist)
    ((_ value . _) value)
    (_ #f)))

(define (duplicates lst)
  (let loop ((lst lst) (seen '()) (dups '()))
    ;; gulie:suppress unused-variable
    (match lst
      (() (reverse dups))
      ((x . rest)
       (loop rest (cons x seen)
             (if (and (member x seen) (not (member x dups)))
                 (cons x dups)
                 dups))))))

(define %host-ports
  (let* ((ports (read-ports %file))
         (numbers (map car ports))
         (names (map (lambda (p) (plist-ref (cdr p) ':name)) ports)))
    (unless (every (lambda (n) (and (> n 0) (< n 65536))) numbers)
      (error "home/ports.sexp: port out of range:" numbers))
    (unless (every symbol? names)
      (error "home/ports.sexp: every port needs a :name symbol"))
    (let ((dup-ports (duplicates numbers))
          (dup-names (duplicates names)))
      (unless (null? dup-ports)
        (error "home/ports.sexp: port taken twice:" dup-ports))
      (unless (null? dup-names)
        (error "home/ports.sexp: name used twice:" dup-names)))
    ports))

(define (find-port name)
  (or (find (lambda (p) (eq? (plist-ref (cdr p) ':name) name)) %host-ports)
      (error "home/ports.sexp: no port named" name)))

(define (host-port name)
  "The port number registered under NAME."
  (car (find-port name)))

(define (host-port-ref name key)
  "Property KEY of the port registered under NAME; KEY is a symbol with a
colon, as `read' gives it (':bind)."
  (plist-ref (cdr (find-port name)) key))

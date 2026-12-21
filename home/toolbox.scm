;;; home/toolbox.scm — Toolbx containers from home/toolboxes.sexp.
;;;
;;; The list is data, read with `read' (like secrets/registry.sexp): a form
;;; other than (toolbox NAME :image STRING :tag STRING) is an error when
;;; home.scm is evaluated.

(define-module (home toolbox)
  #:use-module (gnu services)
  #:use-module (ice-9 match)
  #:use-module (sem services toolbox)
  #:export (%toolbox-services))

(define %toolboxes-file
  (string-append (dirname (search-path %load-path "home/toolbox.scm"))
                 "/toolboxes.sexp"))

(define (form->container form)
  ;; gulie:suppress unused-variable
  (match form
    (('toolbox (? symbol? name) . (? list? plist))
     ;; `read' gives :image and :tag as plain symbols.
     (let ((image (and=> (memq ':image plist) cadr))
           (tag   (and=> (memq ':tag plist) cadr)))
       (unless (and (string? image) (string? tag))
         (error "home/toolboxes.sexp: :image and :tag must be strings:" form))
       (toolbox-container
        (name (symbol->string name))
        (image (string-append image ":" tag)))))
    (_ (error "home/toolboxes.sexp: expected (toolbox NAME :image ... :tag ...):"
              form))))

(define %containers
  (call-with-input-file %toolboxes-file
    (lambda (port)
      (let loop ((acc '()))
        ;; gulie:suppress unused-variable
        (match (read port)
          ((? eof-object?) (reverse acc))
          (form (loop (cons (form->container form) acc))))))))

(define %toolbox-services
  (list (service home-toolbox-service-type
                 (home-toolbox-configuration
                  (containers %containers)))))

;;; home/models.scm — local model weights from home/models.sexp.
;;;
;;; Weights that a tool would otherwise download on first use (often
;;; without a hash) are fetched by Guix instead: one origin per file, pinned
;;; to the repository commit and the sha256 of the file, linked into
;;; ~/.local/share/models/gguf, the one place for model weights (see HF_HOME
;;; in home/shell.scm).  The list is data, read with `read'; its keys (:repo)
;;; read as symbols that start with a colon.  A file dropped from the list
;;; leaves the store with the last home generation that uses it: rollback
;;; and garbage collection go with the home generations.

(define-module (home models)
  #:use-module (gnu home services)
  #:use-module (guix base16)
  #:use-module (guix download)
  #:use-module (guix packages)
  #:use-module (ice-9 match)
  #:use-module (srfi srfi-1)
  #:export (%gguf-models
            %model-services))

(define %file
  (search-path %load-path "home/models.sexp"))

(define %gguf-dir ".local/share/models/gguf")

(define (plist-ref plist key)
  ;; gulie:suppress unused-variable
  (match (memq key plist)
    ((_ value . _) value)
    (_ #f)))

(define (hex? str len)
  (and (string? str) (= (string-length str) len)
       (string-every (char-set-union (char-set #\0 #\1 #\2 #\3 #\4 #\5 #\6
                                               #\7 #\8 #\9)
                                     (string->char-set "abcdef"))
                     str)))

(define (check-model name plist)
  (let ((file (plist-ref plist ':file)))
    (unless (string? (plist-ref plist ':repo))
      (error "home/models.sexp: :repo must be a string:" name))
    (unless (hex? (plist-ref plist ':revision) 40)
      (error "home/models.sexp: :revision must be a 40-hex commit:" name))
    (unless (hex? (plist-ref plist ':sha256) 64)
      (error "home/models.sexp: :sha256 must be 64 hex digits:" name))
    (unless (and (string? file) (string-suffix? ".gguf" file)
                 (not (string-index file #\/)))
      (error "home/models.sexp: :file must be a plain FILE.gguf:" name))
    (unless (and (integer? (plist-ref plist ':size))
                 (positive? (plist-ref plist ':size)))
      (error "home/models.sexp: :size must be a positive integer:" name))))

(define (read-models file)
  (call-with-input-file file
    (lambda (port)
      (let loop ((acc '()))
        ;; gulie:suppress unused-variable
        (match (read port)
          ((? eof-object?) (reverse acc))
          (('gguf (? symbol? name) . (? list? plist))
           (check-model name plist)
           (loop (cons (cons name plist) acc)))
          (form (error "home/models.sexp: not a gguf form:" form)))))))

(define %gguf-models
  ;; ((NAME . PLIST) ...), names and file names unique.
  (let* ((models (read-models %file))
         (names (map car models))
         (files (map (lambda (m) (plist-ref (cdr m) ':file)) models)))
    (unless (= (length names) (length (delete-duplicates names)))
      (error "home/models.sexp: a name is used twice:" names))
    (unless (= (length files) (length (delete-duplicates files)))
      (error "home/models.sexp: a file is listed twice:" files))
    models))

(define (model-origin plist)
  (let ((file (plist-ref plist ':file)))
    (origin
      (method url-fetch)
      (uri (string-append "https://huggingface.co/" (plist-ref plist ':repo)
                          "/resolve/" (plist-ref plist ':revision) "/" file))
      (file-name file)
      (sha256 (base16-string->bytevector (plist-ref plist ':sha256))))))

(define %model-services
  (list
   (simple-service 'gguf-models home-files-service-type
                   (map (lambda (m)
                          (list (string-append %gguf-dir "/"
                                               (plist-ref (cdr m) ':file))
                                (model-origin (cdr m))))
                        %gguf-models))
   ;; lexicon-cli looks for its models here; a model it downloads itself
   ;; (a --model key that is not in the list) lands in the same directory.
   (simple-service 'gguf-models-env home-environment-variables-service-type
                   `(("LEXICON_MODELS_DIR" . ,(string-append "$HOME/" %gguf-dir))))))

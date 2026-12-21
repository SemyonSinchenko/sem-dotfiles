;;; home/games.scm — games from Guix and their add-ons.
;;;
;;; Warzone 2100 mods come from home/warzone-mods.sexp (data, read with
;;; `read').  Each mod is a fixed-output download linked into Warzone's
;;; user directory; a Warzone version outside a mod's tested range is an
;;; error when home.scm is evaluated, so an upgrade that may break a mod
;;; stops `guix home reconfigure' instead of breaking the game.

(define-module (home games)
  #:use-module (gnu home services)
  #:use-module (sem packages games)
  #:use-module (guix download)
  #:use-module (guix packages)
  #:use-module (guix utils)
  #:use-module (ice-9 match)
  #:export (%games-services))

(define %warzone-mods-file
  (string-append (dirname (search-path %load-path "home/games.scm"))
                 "/warzone-mods.sexp"))

(define %warzone-version (package-version warzone2100/fixed))

(define %warzone-mod-types
  ;; Directories Warzone creates under mods/ (src/main.cpp).  All but
  ;; campaign are kept per Warzone version.
  '(autoload global multiplay music campaign))

(define (warzone-mod-target type name)
  (string-append ".local/share/warzone2100/mods/"
                 (if (eq? type 'campaign)
                     "campaign"
                     (string-append %warzone-version "/" (symbol->string type)))
                 "/" name ".wz"))

(define (warzone-compatible? wz-min wz-tested)
  (and (version>=? %warzone-version wz-min)
       (or (version-prefix? wz-tested %warzone-version)
           (not (version>? %warzone-version wz-tested)))))

(define (form->warzone-mod form)
  ;; Returns (TARGET FILE-LIKE).
  ;; gulie:suppress unused-variable
  (match form
    (('mod (? symbol? name) . (? list? plist))
     (let* ((get (lambda (key) (and=> (memq key plist) cadr)))
            (type (get ':type))
            (url (get ':url))
            (hash (get ':sha256))
            (wz-min (get ':wz-min))
            (wz-tested (get ':wz-tested))
            (name (symbol->string name)))
       (unless (memq type %warzone-mod-types)
         (error "home/warzone-mods.sexp: :type must be one of"
                %warzone-mod-types form))
       (unless (and (string? url) (string? hash)
                    (string? wz-min) (string? wz-tested))
         (error "home/warzone-mods.sexp: :url, :sha256, :wz-min and :wz-tested must be strings:"
                form))
       (unless (warzone-compatible? wz-min wz-tested)
         (error (string-append
                 "Warzone 2100 " %warzone-version " is outside the tested range of mod "
                 name " (" wz-min " .. " wz-tested ".x).  Try the mod with this "
                 "version, then raise :wz-tested in home/warzone-mods.sexp, or "
                 "remove the mod.")))
       (list (warzone-mod-target type name)
             (origin
               (method url-fetch)
               (uri url)
               (file-name (string-append "warzone2100-mod-" name ".wz"))
               (sha256 (base32 hash))))))
    (_ (error "home/warzone-mods.sexp: expected (mod NAME :type ... :url ... :sha256 ... :wz-min ... :wz-tested ...):"
              form))))

(define %warzone-mods
  (call-with-input-file %warzone-mods-file
    (lambda (port)
      (let loop ((acc '()))
        ;; gulie:suppress unused-variable
        (match (read port)
          ((? eof-object?) (reverse acc))
          (form (loop (cons (form->warzone-mod form) acc))))))))

(define %games-services
  (list
   (simple-service 'games-packages home-profile-service-type
                   (list warzone2100/fixed))
   (simple-service 'warzone-mods home-files-service-type
                   %warzone-mods)))

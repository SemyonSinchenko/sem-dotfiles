;;; home/openmw.scm — OpenMW with Morrowind from Steam and mods from
;;; home/openmw-mods.sexp.
;;;
;;; Each mod archive comes from the Nextcloud folder Games/OpenMW/mods
;;; (local-file) and is unpacked into its own store item.  The unpack
;;; checks the archive's sha256 (url-fetch of a file:// URI would not)
;;; and that every listed data directory and plugin is there.
;;; ~/.config/openmw/openmw.cfg is written on activation: the game's
;;; "Data Files", the mods' data directories, the content in load order
;;; and the fallback values that openmw-iniimporter reads from the game's
;;; Morrowind.ini.  The file is regenerated on every reconfigure; the one
;;; found the first time is kept as openmw.cfg.before-guix.
;;;
;;; Until the Nextcloud folder exists (a new machine before the first
;;; sync, or a build container) only the game is installed and openmw.cfg
;;; is left alone.

(define-module (home openmw)
  #:use-module (gnu home services)
  #:use-module (gnu packages backup)
  #:use-module (gnu packages compression)
  #:use-module (gnu packages game-development)
  #:use-module (gnu packages gnupg)
  #:use-module (guix gexp)
  #:use-module (guix modules)
  #:use-module (guix packages)
  #:use-module (guix utils)
  #:use-module (home desktop)
  #:use-module (ice-9 match)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-9)
  #:export (%openmw-services))

(define %mods-file
  (string-append (dirname (search-path %load-path "home/openmw.scm"))
                 "/openmw-mods.sexp"))

(define %mods-directory
  ;; Where the archives live: in the synced Nextcloud folder.
  (string-append (getenv "HOME") "/" %nextcloud-directory "/Games/OpenMW/mods"))

(define %openmw-version (package-version openmw))

(define-record-type <game>
  (make-game directory content archives)
  game?
  (directory game-directory)            ; relative to $HOME
  (content   game-content)
  (archives  game-archives))

(define-record-type <mod>
  (make-mod name archive sha256 data content openmw-min openmw-tested)
  mod?
  (name          mod-name)
  (archive       mod-archive)
  (sha256        mod-sha256)
  (data          mod-data)
  (content       mod-content)
  (openmw-min    mod-openmw-min)
  (openmw-tested mod-openmw-tested))

(define (plist-ref plist key)
  (and=> (memq key plist) cadr))

(define (string-list? x)
  (and (list? x) (every string? x)))

(define (form->entry form)
  ;; gulie:suppress unused-variable
  (match form
    (('game . (? list? plist))
     (let ((directory (plist-ref plist ':directory))
           (content (plist-ref plist ':content))
           (archives (plist-ref plist ':archives)))
       (unless (and (string? directory) (string-list? content)
                    (string-list? archives))
         (error "home/openmw-mods.sexp: bad game form:" form))
       (make-game directory content archives)))
    (('mod (? symbol? name) . (? list? plist))
     (let ((get (lambda (key) (plist-ref plist key))))
       (unless (and (string? (get ':archive)) (string? (get ':sha256))
                    (string? (get ':source))
                    (string-list? (get ':data)) (pair? (get ':data))
                    (string-list? (get ':content))
                    (string? (get ':openmw-min)) (string? (get ':openmw-tested)))
         (error "home/openmw-mods.sexp: bad mod form:" form))
       (make-mod (symbol->string name) (get ':archive) (get ':sha256)
                 (get ':data) (get ':content)
                 (get ':openmw-min) (get ':openmw-tested))))
    (('load-order . (? string-list? plugins))
     (cons 'load-order plugins))
    (_ (error "home/openmw-mods.sexp: expected (game ...), (mod ...) or (load-order ...):"
              form))))

(define %entries
  (call-with-input-file %mods-file
    (lambda (port)
      (let loop ((acc '()))
        ;; gulie:suppress unused-variable
        (match (read port)
          ((? eof-object?) (reverse acc))
          (form (loop (cons (form->entry form) acc))))))))

(define %game
  ;; gulie:suppress unused-variable
  (match (filter game? %entries)
    ((game) game)
    (_ (error "home/openmw-mods.sexp: expected exactly one (game ...) form"))))

(define %mods (filter mod? %entries))

(define %load-order
  ;; gulie:suppress unused-variable
  (match (filter pair? %entries)
    ((('load-order . plugins)) plugins)
    (() '())
    (_ (error "home/openmw-mods.sexp: more than one (load-order ...) form"))))

;; Every plugin of a mod is in the load order and vice versa.
(let ((declared (append-map mod-content %mods)))
  (for-each (lambda (plugin)
              (unless (member plugin declared string-ci=?)
                (error "home/openmw-mods.sexp: load-order names a plugin no mod declares:"
                       plugin)))
            %load-order)
  (for-each (lambda (plugin)
              (unless (member plugin %load-order string-ci=?)
                (error "home/openmw-mods.sexp: plugin missing from load-order:" plugin)))
            declared))

;; An OpenMW outside a mod's tested range stops evaluation.
(for-each
 (lambda (mod)
   (unless (and (version>=? %openmw-version (mod-openmw-min mod))
                (or (version-prefix? (mod-openmw-tested mod) %openmw-version)
                    (not (version>? %openmw-version (mod-openmw-tested mod)))))
     (error (string-append
             "OpenMW " %openmw-version " is outside the tested range of mod "
             (mod-name mod) " (" (mod-openmw-min mod) " .. "
             (mod-openmw-tested mod) ".x).  Try the mod with this version, then "
             "raise :openmw-tested in home/openmw-mods.sexp, or remove the mod."))))
 %mods)

(define (store-name name)
  ;; Characters allowed in a store file name; the rest become "_" (as
  ;; with `guix download').
  (string-map (lambda (c)
                (if (or (char-set-contains? char-set:letter+digit c)
                        (memv c '(#\+ #\- #\. #\_ #\? #\=)))
                    c
                    #\_))
              name))

(define (mod-archive-file mod)
  (let ((file (string-append %mods-directory "/" (mod-archive mod))))
    (when (string=? (mod-sha256 mod) "TODO")
      (error (string-append "home/openmw-mods.sexp: no :sha256 for mod " (mod-name mod)
                            "; run `guix hash' on " file)))
    (unless (file-exists? file)
      (error (string-append "OpenMW mod " (mod-name mod) ": archive not found: " file
                            " (download it from the mod's :source)")))
    (local-file file (store-name (mod-archive mod)))))

(define (mod-tree mod)
  ;; The unpacked archive, checked against the mod form.
  (computed-file
   (string-append "openmw-mod-" (mod-name mod))
   (with-imported-modules (source-module-closure '((guix build utils)
                                                   (guix base32)))
     (with-extensions (list guile-gcrypt)
       #~(begin
           (use-modules (guix build utils) (guix base32) (gcrypt hash)
                        (rnrs bytevectors) (srfi srfi-1) (ice-9 ftw))
           (let ((archive #$(mod-archive-file mod))
                 (name #$(mod-name mod)))
             (unless (bytevector=? (file-sha256 archive)
                                   (nix-base32-string->bytevector #$(mod-sha256 mod)))
               (error (string-append "OpenMW mod " name ": sha256 mismatch for "
                                     #$(mod-archive mod))))
             (mkdir-p #$output)
             (with-directory-excursion #$output
               (if (string-suffix-ci? ".rar" archive)
                   (invoke #$(file-append libarchive "/bin/bsdtar") "-xf" archive)
                   (invoke #$(file-append 7zip "/bin/7z") "x" "-y" "-bd" archive))
               (let ((dirs (map (lambda (d) (if (string-null? d) "." d))
                                '#$(mod-data mod))))
                 (for-each (lambda (d)
                             (unless (and (file-exists? d) (file-is-directory? d))
                               (error (string-append "OpenMW mod " name
                                                     ": no data directory \"" d
                                                     "\" in the archive"))))
                           dirs)
                 ;; Plugin names are matched as OpenMW does: ignoring case.
                 (for-each (lambda (plugin)
                             (unless (any (lambda (d)
                                            (member plugin (or (scandir d) '())
                                                    string-ci=?))
                                          dirs)
                               (error (string-append "OpenMW mod " name ": plugin "
                                                     plugin " is in none of its data directories"))))
                           '#$(mod-content mod))))))))))

(define (mod-data-directories mod)
  (let ((tree (mod-tree mod)))
    (map (lambda (d)
           (if (string-null? d) tree (file-append tree "/" d)))
         (mod-data mod))))

(define (openmw-config-activation)
  (with-imported-modules '((guix build utils))
   #~(begin
      (use-modules (guix build utils) (ice-9 textual-ports) (srfi srfi-1))
      (let* ((home (getenv "HOME"))
             (game (string-append home "/" #$(game-directory %game)))
             (ini (string-append game "/Morrowind.ini"))
             (dir (string-append (or (getenv "XDG_CONFIG_HOME")
                                     (string-append home "/.config"))
                                 "/openmw"))
             (cfg (string-append dir "/openmw.cfg"))
             (header "# Generated by guix home from home/openmw-mods.sexp; edits are lost.")
             (quoted (lambda (s) (string-append "\"" s "\"")))
             (fallbacks
              (if (file-exists? ini)
                  (let ((tmp (string-append dir "/.iniimporter.cfg")))
                    (mkdir-p dir)
                    (call-with-output-file tmp (const #t))
                    (invoke #$(file-append openmw "/bin/openmw-iniimporter")
                            "--fonts" "--no-archives" "--ini" ini "--cfg" tmp)
                    (let ((lines (string-split (call-with-input-file tmp get-string-all)
                                               #\newline)))
                      (delete-file tmp)
                      (filter (lambda (l) (string-prefix? "fallback=" l)) lines)))
                  (begin
                    (format #t "openmw: ~a not found (is Morrowind installed in Steam?); ~
openmw.cfg has no fallback values~%" ini)
                    '()))))
        (mkdir-p dir)
        (when (and (file-exists? cfg)
                   (not (string=? header (call-with-input-file cfg
                                           (lambda (port) (get-line port))))))
          ;; Keep the first hand-made file; a later change (by hand or in the
          ;; launcher's Data Files page) is dropped.
          (if (file-exists? (string-append cfg ".before-guix"))
              (begin
                (delete-file cfg)
                (format #t "openmw: replaced ~a, changed outside guix home~%" cfg))
              (begin
                (rename-file cfg (string-append cfg ".before-guix"))
                (format #t "openmw: kept the previous ~a as openmw.cfg.before-guix~%" cfg))))
        (call-with-output-file cfg
          (lambda (port)
            (define (line key value) (format port "~a=~a~%" key value))
            (display header port)
            (newline port)
            (line "data" (quoted (string-append game "/Data Files")))
            (for-each (lambda (d) (line "data" (quoted d)))
                      (list #$@(append-map mod-data-directories %mods)))
            (for-each (lambda (c) (line "content" c))
                      '#$(append (game-content %game) %load-order))
            (for-each (lambda (a) (line "fallback-archive" a))
                      '#$(game-archives %game))
            (line "encoding" "win1252")
            (for-each (lambda (l) (display l port) (newline port)) fallbacks)))))))

(define %openmw-services
  (cons
   (simple-service 'openmw-package home-profile-service-type (list openmw))
   (if (file-exists? %mods-directory)
       (list (simple-service 'openmw-config home-activation-service-type
                             (openmw-config-activation)))
       (begin
         (format (current-error-port)
                 "warning: ~a does not exist; OpenMW mods and openmw.cfg are not managed~%"
                 %mods-directory)
         '()))))

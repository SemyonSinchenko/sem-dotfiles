;;; sem/packages/docs.scm — documentation tools.

(define-module (sem packages docs)
  #:use-module (guix packages)
  #:use-module (guix gexp)
  #:use-module (guix build-system cargo)
  #:use-module (guix build-system trivial)
  #:use-module ((guix licenses) #:prefix license:)
  #:use-module (gnu packages bash)
  #:use-module (sem packages binaries))

;;; mdbook preprocessors, built from crates.io with the dependencies of
;;; their own Cargo.lock (sem/packages/rust-crates.scm).

(define (mdbook-plugin name version hash home-page synopsis license)
  (package
    (name name)
    (version version)
    (source (crate-source name version hash))
    (build-system cargo-build-system)
    (arguments
     (list #:install-source? #f
           #:tests? #f))                ;tests need a book on disk
    (inputs (cargo-inputs (string->symbol name)
                          #:module '(sem packages rust-crates)))
    (home-page home-page)
    (synopsis synopsis)
    (description (string-append synopsis "."))
    (license license)))

(define mdbook-footnote
  (mdbook-plugin "mdbook-footnote" "0.1.1"
                 "0vl7vdwcwaglwnvkjxsm8yii05yckfx9rwq51bpzqrxxk81s7a41"
                 "https://github.com/daviddrysdale/mdbook-footnote"
                 "mdbook preprocessor for footnotes"
                 license:asl2.0))

(define mdbook-image-size
  (mdbook-plugin "mdbook-image-size" "0.2.1"
                 "0m548vin40cqc033q3iliadsxpcjpdrr39cir6zc7qlad0zi969x"
                 "https://github.com/lhybdv/mdbook-image-size"
                 "mdbook preprocessor for the image size syntax"
                 license:expat))

(define-public mdbook
  ;; One command, `mdbook'; it finds its preprocessors (mdbook-<name>) on
  ;; PATH, and the wrapper puts them there only for itself.
  (package
    (name "mdbook")
    (version (package-version mdbook-bin))
    (source #f)
    (build-system trivial-build-system)
    (arguments
     (list
      #:modules '((guix build utils))
      #:builder
      #~(begin
          (use-modules (guix build utils))
          (let ((bin (string-append #$output "/bin"))
                (libexec (string-append #$output "/libexec/mdbook")))
            (mkdir-p bin)
            (mkdir-p libexec)
            (for-each (lambda (exe)
                        (symlink exe (string-append libexec "/" (basename exe))))
                      (list #$(file-append mdbook-footnote "/bin/mdbook-footnote")
                            #$(file-append mdbook-image-size "/bin/mdbook-image-size")))
            (call-with-output-file (string-append bin "/mdbook")
              (lambda (port)
                (format port "#!~a/bin/sh~%~
                              export PATH=\"~a${PATH:+:}$PATH\"~%~
                              exec ~a/bin/mdbook \"$@\"~%"
                        #$bash-minimal libexec #$mdbook-bin)))
            (chmod (string-append bin "/mdbook") #o555)))))
    (inputs (list bash-minimal mdbook-bin mdbook-footnote mdbook-image-size))
    (home-page "https://rust-lang.github.io/mdBook/")
    (synopsis "mdbook with the footnote and image-size preprocessors")
    (description "The mdbook command; the mdbook-footnote and
mdbook-image-size preprocessors are on its PATH only.")
    (license license:mpl2.0)))

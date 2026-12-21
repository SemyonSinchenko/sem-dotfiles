;;; sem/services/toolbox.scm — desired Toolbx containers.
;;;
;;; Like (sem services flatpak): the executor is the host's toolbox and
;;; podman (explicit paths); Guix only describes the containers.  On
;;; activation:
;;;   - a container from the list that does not exist is created:
;;;       toolbox create --assumeyes --image <image>:<tag> <name>
;;;   - one that exists with another image is reported, not touched: a
;;;     container holds state (installed packages, files outside $HOME), so
;;;     recreating it is the human's decision (toolbox rm -f <name>, then
;;;     guix home reconfigure);
;;;   - Toolbx containers that are not in the list are reported, so that
;;;     forgotten ones show up on every reconfigure.
;;; Nothing is ever removed.  Without toolbox on the machine (sandbox)
;;; activation only prints what it would do.

(define-module (sem services toolbox)
  #:use-module (gnu home services)
  #:use-module (gnu services)
  #:use-module (guix gexp)
  #:use-module (guix records)
  #:use-module (srfi srfi-1)
  #:export (toolbox-container
            toolbox-container?
            toolbox-container-name
            toolbox-container-image
            home-toolbox-configuration
            home-toolbox-service-type))

;; gulie:suppress unused-variable
(define-record-type* <toolbox-container> toolbox-container make-toolbox-container
  toolbox-container?
  (name  toolbox-container-name)                 ;"lbug-gar"
  (image toolbox-container-image))               ;"registry.fedoraproject.org/fedora-toolbox:45"

;; gulie:suppress unused-variable
(define-record-type* <home-toolbox-configuration>
  home-toolbox-configuration make-home-toolbox-configuration
  home-toolbox-configuration?
  (toolbox    home-toolbox-binary (default "/usr/bin/toolbox"))
  (podman     home-toolbox-podman (default "/usr/bin/podman"))
  (containers home-toolbox-containers (default '())))

(define (toolbox-activation config)
  (let ((toolbox (home-toolbox-binary config))
        (podman  (home-toolbox-podman config))
        (wanted  (map (lambda (c)
                        (cons (toolbox-container-name c)
                              (toolbox-container-image c)))
                      (home-toolbox-containers config))))
    ;; Activation gexps are spliced into one script: no use-modules here,
    ;; hence the (@ module name) references.
    #~(let* ((open-pipe* (@ (ice-9 popen) open-pipe*))
             (close-pipe (@ (ice-9 popen) close-pipe))
             (read-line  (@ (ice-9 rdelim) read-line))
             (live? (and (file-exists? #$toolbox) (file-exists? #$podman)))
             ;; name -> image of the existing Toolbx containers.
             (have (if live?
                       (let ((port (open-pipe* OPEN_READ #$podman "ps" "--all"
                                               "--filter" "label=com.github.containers.toolbox=true"
                                               "--format" "{{.Names}}\t{{.Image}}")))
                         (let loop ((acc '()))
                           (let ((line (read-line port)))
                             (if (eof-object? line)
                                 (begin (close-pipe port) acc)
                                 (let ((fields (string-split line #\tab)))
                                   (loop (if (= 2 (length fields))
                                             (cons (cons (car fields) (cadr fields)) acc)
                                             acc)))))))
                       '())))
        (unless live?
          (format #t "toolbox: no ~a or ~a, only printing~%" #$toolbox #$podman))
        (for-each
         (lambda (c)
           (let* ((name (car c))
                  (image (cdr c))
                  (current (assoc-ref have name)))
             (cond ((not current)
                    (format #t "toolbox: create ~a from ~a~%" name image)
                    (force-output)
                    (when live?
                      (unless (zero? (system* #$toolbox "create" "--assumeyes"
                                              "--image" image name))
                        (format #t "toolbox: FAILED to create ~a (continuing)~%" name))))
                   ((not (string=? current image))
                    (format #t "toolbox: ~a runs ~a, wanted ~a; to recreate: \
toolbox rm -f ~a, then guix home reconfigure~%"
                            name current image name)))))
         '#$wanted)
        (for-each
         (lambda (c)
           (unless (assoc (car c) '#$wanted)
             (format #t "toolbox: ~a (~a) is not in home/toolboxes.sexp~%"
                     (car c) (cdr c))))
         have))))

(define home-toolbox-service-type
  (service-type
   (name 'home-toolbox)
   (extensions
    (list (service-extension home-activation-service-type
                             toolbox-activation)))
   (compose concatenate)
   (extend (lambda (config containers)
             (home-toolbox-configuration
              (inherit config)
              (containers (append (home-toolbox-containers config) containers)))))
   (default-value (home-toolbox-configuration))
   (description "Desired Toolbx containers: create missing ones, report
the rest.")))

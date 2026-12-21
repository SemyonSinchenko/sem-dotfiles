;;;; Build the Nyxt GTK application without ocicl.
;;;;
;;;; The upstream makefile runs `ocicl install', which downloads the Lisp
;;;; dependencies.  A Guix build has no network, so the dependencies come
;;;; from the release tarball nyxt-<version>-ocicl.tar.gz (unpacked to
;;;; NYXT_DEPS), and this file does what ocicl-runtime does: it resolves
;;;; every system to the .asd file pinned in ocicl.csv.  Systems that are
;;;; not in ocicl.csv (secondary systems of a pinned project) are taken
;;;; from the first .asd file with that name under NYXT_DEPS.
;;;;
;;;; Environment: NYXT_SRC (source tree), NYXT_DEPS (the ocicl/ directory).

(require "asdf")

(defvar *src* (uiop:ensure-directory-pathname (uiop:getenv "NYXT_SRC")))
(defvar *deps* (uiop:ensure-directory-pathname (uiop:getenv "NYXT_DEPS")))

(defvar *pins* (make-hash-table :test #'equal)
  "System name -> .asd file pinned in ocicl.csv.")

(defvar *asd-files* (make-hash-table :test #'equal)
  "File name of every .asd under NYXT_DEPS -> its path (fallback).")

;; ocicl.csv lines: "system, oci-or-git-reference, relative/path.asd".
;; A pin without its file means the dependency tarball does not match
;; this source commit: stop instead of building with other versions.
(with-open-file (in (merge-pathnames "ocicl.csv" *src*))
  (loop for line = (read-line in nil)
        while line
        for name = (subseq line 0 (position #\, line))
        for rel = (string-trim " " (subseq line (1+ (position #\, line :from-end t))))
        for asd = (merge-pathnames rel *deps*)
        do (unless (probe-file asd)
             (format *error-output* "~&ocicl.csv pins ~a, but ~a is not in the dependency tarball~%"
                     name rel)
             (uiop:quit 2))
           (setf (gethash name *pins*) asd)))

(dolist (asd (directory (merge-pathnames "**/*.asd" *deps*)))
  (unless (gethash (pathname-name asd) *asd-files*)
    (setf (gethash (pathname-name asd) *asd-files*) asd)))

;; Only the search function below finds systems: no ~/common-lisp, no
;; inherited source registry.
(asdf:initialize-source-registry '(:source-registry :ignore-inherited-configuration))
(push (lambda (name)
        (let* ((name (asdf:coerce-name name))
               (primary (asdf:primary-system-name name)))
          (cond ((string= primary "nyxt") (merge-pathnames "nyxt.asd" *src*))
                ((gethash name *pins*))
                ((gethash primary *pins*))
                ((gethash primary *asd-files*)))))
      asdf:*system-definition-search-functions*)

(asdf:load-asd (merge-pathnames "libraries/nasdf/nasdf.asd" *src*))
(asdf:load-asd (merge-pathnames "nyxt.asd" *src*))
(asdf:load-system :nyxt/gtk-application)
;; Shared libraries are reopened by name at startup (LD_LIBRARY_PATH from
;; the wrapper), not from the paths of the build environment.
(uiop:symbol-call :nyxt :prepare-relocatable-libraries)
(asdf:make :nyxt/gtk-application)
(uiop:quit 0)

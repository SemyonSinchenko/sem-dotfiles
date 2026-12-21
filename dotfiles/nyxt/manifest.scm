;;; dotfiles/nyxt/manifest.scm — Common Lisp environment for Nyxt configuration and
;;; Lisp practice:  guix time-machine -C channels.scm -- shell -m dotfiles/nyxt/manifest.scm
;;;
;;; The SBCL here is the one Nyxt is built with (sem/packages/nyxt.scm),
;;; so fasls compiled in this shell (slynk included) load into Nyxt too.

(specifications->manifest
 '("sbcl"
   "sbcl-slynk"                         ; server side of Emacs Sly
   "sbcl-alexandria"
   "sbcl-serapeum"
   "sbcl-fiveam"                        ; tests
   "rlwrap"))                           ; line editing for a bare sbcl REPL

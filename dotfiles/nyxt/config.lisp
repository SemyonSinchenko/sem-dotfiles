;;;; Nyxt configuration, linked to ~/.config/nyxt/config.lisp by
;;;; home/desktop.scm (read-only: edit it here and run guix home reconfigure).
;;;;
;;;; Nyxt loads this file at startup.  After guix home reconfigure, the
;;;; load-config-file command reloads it without a restart.
;;;; Larger pieces go into separate files next to this one, loaded with
;;;; define-nyxt-user-system-and-load.

(in-package #:nyxt-user)

;;; Slynk: a REPL inside the running browser for Emacs Sly.
;;; slynk comes from the home profile (sbcl-slynk, home/home.scm), compiled
;;; by the same SBCL that Nyxt is built with.  Port 4006: Emacs's own Sly
;;; uses 4005.

(defvar *slynk-port* 4006
  "Port of the Slynk server started by `start-slynk'.")

(define-command-global start-slynk (&key (port *slynk-port*))
  "Start a Slynk server on localhost:PORT.
Connect from Emacs with M-x sly-connect RET localhost RET PORT."
  (asdf:load-system :slynk)
  (uiop:symbol-call :slynk :create-server :port port :dont-close t)
  (echo "Slynk server on localhost:~a (M-x sly-connect)." port))

(define-command-global stop-slynk (&key (port *slynk-port*))
  "Stop the Slynk server on PORT."
  (uiop:symbol-call :slynk :stop-server port)
  (echo "Slynk server on port ~a stopped." port))

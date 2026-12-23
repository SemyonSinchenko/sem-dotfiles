;;; home/audit-allow.sexp — what bin/sem-audit accepts although it does not
;;; come from Guix, an rpm of the image or os/files.
;;;
;;; Pure data, read as EDN by bin/sem-audit (never evaluated).  One form per
;;; entry:
;;;   (allow "PATTERN" :reason "why it stays outside Guix")
;;; PATTERN is matched against the whole item of a finding (a path, a unit
;;; name, "APP (user, REMOTE)", ...).  `*' matches any run of characters
;;; and a leading `~/' is the home directory.  Keep this list short: every
;;; entry is something the system cannot restore from this repository.

(allow "~/.local/bin/run-*"
       :reason "sem-dev-container launchers (symlinks into its checkout)")

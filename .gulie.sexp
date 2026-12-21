;; gulie configuration: the Guile linter of the pre-commit hook guile-lint
;; (bin/sysconfig-check.sh gulie).  Read with `read': one alist.
;;
;; In the code, `;; gulie:suppress unused-variable' silences the next line.
;; It marks warnings about variables that a macro introduced, not the
;; source: `match' (failure), `define-record-type*', `origin' (x, w).
;; Use it only for such lines; an unused variable written by hand is fixed.
((line-length . 118)
 (max-blank-lines . 2))

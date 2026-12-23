;;; sem/services/toolchains.scm — JDK/Python/Rust versions as store profiles.
;;;
;;; A stateless replacement for sdkman/rustup/pyenv: each declared version
;;; is a separate Guix profile (`profile' is file-like) that home-files
;;; symlinks into ~/.local/share/toolchains/<kind>-<version>.
;;; Switching is done by the shell functions use-java/use-python/use-rust:
;;; drop other versions of that kind from PATH, add the chosen one, set
;;; variables (JAVA_HOME etc.).  Rollback is `guix home roll-back`.
;;;
;;; Additionally, ~/.local/share/toolchains/python-all/bin holds only the
;;; versioned names (python3.12, python3.15, ...) of all Python versions: uv
;;; finds them in PATH (`uv venv -p 3.12') with UV_PYTHON_PREFERENCE=only-system.

(define-module (sem services toolchains)
  #:use-module (gnu home services)
  #:use-module (gnu home services shells)
  #:use-module (gnu services)
  #:use-module (guix gexp)
  #:use-module (guix profiles)
  #:use-module (guix records)
  #:use-module (ice-9 match)
  #:use-module (srfi srfi-1)
  #:export (toolchain
            toolchain?
            toolchain-kind
            toolchain-version
            home-toolchains-configuration
            home-toolchains-service-type))

;; gulie:suppress unused-variable
(define-record-type* <toolchain> toolchain make-toolchain toolchain?
  (kind     toolchain-kind)            ;"java" | "python" | "rust"
  (version  toolchain-version)         ;"25", "3.12", "1.96"
  (packages toolchain-packages))       ;list of packages (or (package "output"))

;; gulie:suppress unused-variable
(define-record-type* <home-toolchains-configuration>
  home-toolchains-configuration make-home-toolchains-configuration
  home-toolchains-configuration?
  (toolchains home-toolchains-toolchains (default '()))
  ;; Default version for each kind: (("java" . "21") ...)
  (defaults   home-toolchains-defaults (default '())))

(define %root ".local/share/toolchains")

(define (toolchain-dir tc)
  (string-append (toolchain-kind tc) "-" (toolchain-version tc)))

(define (toolchain-profile tc)
  (profile
    (name (string-append "toolchain-" (toolchain-dir tc)))
    (content (packages->manifest (toolchain-packages tc)))
    ;; Only bin/lib/include/share as is; no hooks (info, fonts...).
    (hooks '())))

(define (python-all-bin toolchains)
  "Directory with pythonX.Y symlinks to all declared Python versions."
  (let ((pys (filter (lambda (tc) (string=? (toolchain-kind tc) "python"))
                     toolchains)))
    (computed-file
     "python-all"
     #~(begin
         (mkdir #$output)
         (mkdir (string-append #$output "/bin"))
         (for-each
          (lambda (entry)
            (let ((version (car entry)) (profile (cadr entry)))
              (symlink (string-append profile "/bin/python" version)
                       (string-append #$output "/bin/python" version))))
          (list #$@(map (lambda (tc)
                          #~(list #$(toolchain-version tc)
                                  #$(toolchain-profile tc)))
                        pys)))))))

(define (toolchains-files config)
  (let ((tcs (home-toolchains-toolchains config)))
    (cons (list (string-append %root "/python-all") (python-all-bin tcs))
          (map (lambda (tc)
                 (list (string-append %root "/" (toolchain-dir tc))
                       (toolchain-profile tc)))
               tcs))))

(define %use-functions
  ;; bash; stateless: everything is derived from PATH and the toolchains dir.
  "
__sem_toolchains=\"$HOME/.local/share/toolchains\"
__sem_use() {   # kind version
  local kind=$1 ver=$2 dir=\"$__sem_toolchains/$1-$2\"
  if [ -z \"$ver\" ] || [ ! -d \"$dir\" ]; then
    echo \"use-$kind: available:\" \\
      $(cd \"$__sem_toolchains\" && ls -d \"$kind\"-* 2>/dev/null | sed \"s/^$kind-//\") >&2
    return 1
  fi
  PATH=$(printf '%s' \"$PATH\" | tr ':' '\\n' | grep -v \"^$__sem_toolchains/$kind-\" | paste -sd:)
  export PATH=\"$dir/bin:$PATH\"
  case $kind in
    java)   export JAVA_HOME=\"$dir\" ;;
    python) export UV_PYTHON=\"$dir/bin/python$ver\" ;;
    rust)   export RUST_SRC_PATH=\"$dir/lib/rustlib/src/rust/library\" ;;
  esac
  hash -r
}
use-java()   { __sem_use java \"$1\"; }
use-python() { __sem_use python \"$1\"; }
use-rust()   { __sem_use rust \"$1\"; }
# sdkman compatibility for muscle memory: `sdk use java 11.0.21-tem' and
# `sdk use java 25' both pick java-11 / java-25.  sdkman itself only
# changes PATH, JAVA_HOME and a `current' symlink; there is no
# update-alternatives, so use-java does the same job.
sdk() {
  local cmd=$1 kind=$2 ver=$3
  case $cmd in
    use|u)
      ver=${ver%%-*}
      case $kind in
        java) ver=${ver%%.*} ;;
        *)    ver=$(printf '%s' \"$ver\" | cut -d. -f1,2) ;;
      esac
      __sem_use \"$kind\" \"$ver\" ;;
    current|c)
      local k
      for k in ${kind:-java python rust}; do
        printf '%s: %s\\n' \"$k\" \"$(printf '%s' \"$PATH\" | tr ':' '\\n' |
          grep -m1 \"^$__sem_toolchains/$k-\" |
          sed \"s|^$__sem_toolchains/$k-||; s|/bin$||\")\"
      done ;;
    list|ls|l)
      (cd \"$__sem_toolchains\" && ls -d ${kind:-*}-* 2>/dev/null |
         grep -v '^python-all$') ;;
    default|d)
      echo 'sdk default: the defaults are declared in home/home.scm' \\
           '(home-toolchains-configuration defaults); use `sdk use` here.' >&2
      return 1 ;;
    *)
      echo 'sdk (Guix toolchains): sdk use KIND VERSION | sdk current [KIND]' \\
           '| sdk list [KIND]' >&2
      return 1 ;;
  esac
}
")

(define (toolchains-bashrc config)
  (list
   (plain-file
    "toolchains.bash"
    (string-append
     %use-functions
     "export PATH=\"$__sem_toolchains/python-all/bin:$PATH\"\n"
     (string-concatenate
      (map (match-lambda
             ((kind . version)
              (string-append "__sem_use " kind " " version " 2>/dev/null\n")))
           (home-toolchains-defaults config)))))))

(define home-toolchains-service-type
  (service-type
   (name 'home-toolchains)
   (extensions
    (list (service-extension home-files-service-type toolchains-files)
          (service-extension home-bash-service-type
                             (lambda (config)
                               (home-bash-extension
                                (bashrc (toolchains-bashrc config)))))
          (service-extension home-environment-variables-service-type
                             (const '(("UV_PYTHON_DOWNLOADS" . "never")
                                      ("UV_PYTHON_PREFERENCE" . "only-system"))))))
   (default-value (home-toolchains-configuration))
   (description "JDK/Python/Rust versions as separate store profiles and
the use-java/use-python/use-rust functions and an sdkman-like `sdk'.")))

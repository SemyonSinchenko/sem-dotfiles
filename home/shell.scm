;;; home/shell.scm — the bash environment (replaces the host .bashrc/.profile).
;;;
;;; Before: .bashrc sourced .profile, .bash_profile sourced .bashrc and then
;;; repeated the contents of .profile (cargo env, limbo env, scala-cli,
;;; Toolbox), so in a login shell every line ran twice and PATH
;;; accumulated duplicates (35 entries).  EDITOR was set twice, differently
;;; ("emacsc -nw", a typo, and "emacsclient -nw").
;;;
;;; Now: a single source, this file.  guix home generates
;;; ~/.bash_profile (sources ~/.profile from guix home and ~/.bashrc) and
;;; ~/.bashrc; PATH is assembled in one place by idempotent functions
;;; (__sem_path, __sem_front), so re-sourcing creates no duplicates.
;;;
;;; Removed: ~/.cargo/env (toolchains are packages),
;;; sdkman (use-java), pnpm/bun/PNPM_HOME (tools live in the channel),
;;; /usr/local/go/bin and ~/go/bin (go from Guix; openspdd is EVAL),
;;; ~/.atuin/bin (atuin from Guix), ~/.limbo/env (limbo is EVAL, no binary
;;; in Guix), PKG_CONFIG_PATH=/usr/local/lib/pkgconfig (builds go in guix
;;; shell), DOCKER_HOST (Docker is dropped), scala-cli from the cache
;;; (CHANNEL), ~/JDTLS/bin (jdtls-bin in the Emacs profiles).
;;; No secrets here: the 10 exports from .profile are replaced by the
;;; secret wrappers (home/secrets.scm).

(define-module (home shell)
  #:use-module (gnu home services)
  #:use-module (gnu home services shells)
  #:use-module (gnu services)
  #:use-module (guix gexp)
  #:export (%shell-services))

(define %path-front
  ;; The secret-granting wrappers (home/secrets.scm) must come before the
  ;; real commands, including before ~/.guix-home/profile/bin, which
  ;; guix home prepends to PATH after our fragments.  Hence "move to the
  ;; front", and once more at the end of ~/.bashrc.  POSIX sh.
  "__sem_front() {
  _p=; _ifs=$IFS; IFS=:
  for _d in $PATH; do [ \"$_d\" = \"$1\" ] || _p=\"${_p:+$_p:}$_d\"; done
  IFS=$_ifs; PATH=\"$1${_p:+:$_p}\"; unset _p _d _ifs
}
__sem_front \"$HOME/.local/lib/sem-secrets/bin\"
export PATH
unset -f __sem_front
")

(define %path-profile
  ;; ~/.profile (guix home) may be sourced several times (login shell,
  ;; nested bash -l, `guix home container'), and
  ;; home-environment-variables with "$PATH" would append duplicates each
  ;; time.  So PATH is handled by a function: add only if not present yet.
  ;; ~/.local/bin, ~/bin (the user's scripts) go first, as before; JetBrains
  ;; Toolbox and coursier go last while their binaries are outside Guix.
  (plain-file
   "sem-path.sh"
   (string-append "__sem_path() {  # dir [after]
  case \":$PATH:\" in *\":$1:\"*) return ;; esac
  if [ \"$2\" = after ]; then PATH=\"$PATH:$1\"; else PATH=\"$1:$PATH\"; fi
}
__sem_path \"$HOME/bin\"
__sem_path \"$HOME/.local/bin\"
__sem_path \"$HOME/.local/share/coursier/bin\" after
__sem_path \"$HOME/.local/share/JetBrains/Toolbox/scripts\" after
export PATH
unset -f __sem_path
" %path-front)))

(define %aliases
  `(("ll"  . "eza -lh")                 ;exa is abandoned -> eza (Guix)
    ("lll" . "eza -lah")
    ("ec"  . "emacsclient -nw")         ;socket server = minimal daemon
    ("semsync" . ,(string-append
                   "rclone sync semdav:/ \"$HOME/Org/\" --create-empty-src-dirs"
                   " --fast-list -v --exclude 'elfeed/data/**'"))))

(define %bashrc-extra
  (plain-file
   "sem-bashrc.bash"
   (string-append
   "# --- sem: interactive part (home/shell.scm) ---
# atuin + bash-preexec (both from the guix home profile)
if [ -f \"$HOME/.guix-home/profile/share/bash-preexec/bash-preexec.sh\" ]; then
  . \"$HOME/.guix-home/profile/share/bash-preexec/bash-preexec.sh\"
fi
command -v atuin >/dev/null && eval \"$(atuin init bash)\"
command -v uv  >/dev/null && eval \"$(uv generate-shell-completion bash)\"
command -v uvx >/dev/null && eval \"$(uvx --generate-shell-completion bash)\"

# Prompt: user@host in bold green, the directory in bold blue (as before
# guix home, whose default PS1 has no colours); keeps guix's [env] marker.
PS1='\\[\\e[01;32m\\]\\u@\\h\\[\\e[00m\\]:\\[\\e[01;34m\\]\\w\\[\\e[00m\\]${GUIX_ENVIRONMENT:+ [env]}\\$ '

# Emacs: vterm/ghostel - pass escape sequences through
vterm_printf() {
  if [ -n \"$TMUX\" ] && { [ \"${TERM%%-*}\" = tmux ] || [ \"${TERM%%-*}\" = screen ]; }; then
    printf '\\ePtmux;\\e\\e]%s\\007\\e\\\\' \"$1\"
  elif [ \"${TERM%%-*}\" = screen ]; then
    printf '\\eP\\e]%s\\007\\e\\\\' \"$1\"
  else
    printf '\\e]%s\\e\\\\' \"$1\"
  fi
}

# kitty: last command output in Emacs
kitty_last_output_emacs() {
  local tmp tty_path
  tmp=\"$(mktemp /tmp/kitty-last-output.XXXXXX)\" || return
  cat > \"$tmp\"
  tty_path=\"$(readlink -f /proc/$$/fd/2)\" || return
  exec emacsclient -nw \"$tmp\" <\"$tty_path\" >\"$tty_path\" 2>&1
}

# ~/.bashrc.d - as before (local additions outside the repository)
if [ -d \"$HOME/.bashrc.d\" ]; then
  for rc in \"$HOME\"/.bashrc.d/*; do [ -f \"$rc\" ] && . \"$rc\"; done
  unset rc
fi
# secret wrappers go first (after everything guix home added)
" %path-front)))

(define %shell-services
  (list
   (simple-service 'sem-path home-shell-profile-service-type
                   (list %path-profile))
   (simple-service 'sem-environment home-environment-variables-service-type
                   `(("EDITOR" . "emacsclient -nw")
                     ("VISUAL" . "emacsclient -nw")
                     ;; One place for model weights, so each tool does not
                     ;; download its own copy: Hugging Face (transformers,
                     ;; huggingface_hub, llama.cpp -hf) and llama.cpp's
                     ;; cache; pinned GGUF files (home/models.scm) go to
                     ;; .../models/gguf.  Not backed up: everything can be
                     ;; downloaded again.
                     ("HF_HOME" . "$HOME/.local/share/models/huggingface")
                     ("LLAMA_CACHE" . "$HOME/.local/share/models/llama.cpp")
                     ;; Token budget (input + output) of every `ocr review'
                     ;; and `ocr scan' (open-code-review-bin's bin/ocr); an
                     ;; explicit --max-tokens-budget overrides it.
                     ("OCR_MAX_TOKENS_BUDGET" . "50000000")))
   (service home-bash-service-type
            (home-bash-configuration
             (aliases %aliases)
             (bashrc (list %bashrc-extra))))))

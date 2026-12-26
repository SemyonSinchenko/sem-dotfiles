;;; home/home.scm — the user environment of sem (guix home).
;;;
;;;   guix time-machine -C channels.scm -- home build -L . home/home.scm
;;;   guix time-machine -C channels.scm -- home container -L . home/home.scm
;;;   guix time-machine -C channels.scm -- home reconfigure -L . home/home.scm
;;;

(define-module (home home)
  #:use-module (gnu home)
  #:use-module (gnu packages)
  #:use-module ((gnu packages base) #:select (glibc make-glibc-utf8-locales))
  #:use-module (gnu services)
  #:use-module (guix gexp)
  #:use-module (sem packages binaries)
  #:use-module (sem packages apps)
  #:use-module ((sem packages docs) #:select (mdbook))
  #:use-module ((sem packages devtools) #:select (sem-kdbx-check sem-aws-session))
  #:use-module (sem packages toolchains)
  #:use-module (sem services toolchains)
  #:use-module (sem services dconf)
  #:use-module (sem services out-of-store)
  #:use-module (sem services systemd)
  #:use-module (home shell)
  #:use-module (home emacs)
  #:use-module (home services)
  #:use-module (home configs)
  #:use-module (home flatpak)
  #:use-module (home desktop)
  #:use-module (home fonts)
  #:use-module (home games)
  #:use-module (home gnome)
  #:use-module (home openmw)
  #:use-module (home toolbox)
  #:use-module (home secrets)
  #:use-module (home mcp)
  #:use-module (home models))

(define %repo
  ;; canonicalize: with `-L .` search-path yields "./home/..." (seen in a VM: ~/.emacs.d -> ./emacs)
  (canonicalize-path (dirname (dirname (search-path %load-path "home/home.scm")))))

(define %packages
  (append
   ;; main channel
   (specifications->packages
    '("coreutils" "findutils" "grep" "sed" "gawk" "diffutils" "less"
      ;; No openssh: the host's /usr/bin/ssh is used.  Guix's ssh reads
      ;; Fedora's /etc/ssh/ssh_config, whose crypto-policies include has
      ;; Fedora-only options (GSSAPIKexAlgorithms), and stops there.
      "git" "curl" "make" "eza" "bat" "fd" "fzf" "jq" "nnn"
      "bottom" "atuin" "poetry" "pre-commit"
      "podman-compose" "maven" "node" "nss-certs" "libsecret" "awscli@2"
      ;; difftastic: git diff.external (home/secrets.scm) and difftastic.el
      "difftastic"
      ;; linker of cargo-zigbuild
      "zig"
      ;; Formerly rpm-ostree layers of the host; the OS image does not carry
      ;; them, so they come from here.
      "zstd" "openssl" "perl" "netcat-openbsd" "protobuf" "asciidoc"
      "gnuplot" "nethack"
      ;; rclone: the generated rclone wrapper (home/secrets.scm) and the
      ;; Org sync alias (home/shell.scm) run it from PATH.  mpv is not
      ;; here: only listen.el needs it, and the Emacs profile carries it.
      "rclone" "mupdf"
      ;; Archives, graphs, media, sync, sound (also run by Emacs: nov,
      ;; dired-rsync, dbx graphs, telega, the pomodoro bell)
      "zip" "unzip" "graphviz" "ffmpeg" "rsync" "alsa-utils"
      ;; Formerly cargo install; usbutils (lsusb -t) replaces usbtree
      "macchina" "usbutils"
      ;; Common Lisp: the compiler Nyxt is built with (sem/packages/nyxt.scm),
      ;; and slynk, which the start-slynk command of dotfiles/nyxt/config.lisp
      ;; loads into Nyxt.
      "sbcl" "sbcl-slynk"))
   ;; GUIX_LOCPATH (/etc/profile.d/zz-guix.sh) → ~/.guix-home/profile/lib/locale;
   ;; without locales Guile says "failed to install locale" and prints Cyrillic
   ;; as "?" (seen in a VM).
   (list (make-glibc-utf8-locales glibc #:locales '("en_US" "ru_RU")
                                  #:name "glibc-en-ru-utf8-locales"))
   ;; own channel (CHANNEL-*)
   (list bash-preexec babashka-bin ripgrep-bin lazygit-bin gitleaks-bin gh-bin duckdb-bin uv-bin
         hardwood-cli-bin aider sem-kdbx-check sem-aws-session
         hugo-bin ruff-bin cargo-zigbuild-bin mdbook
         ;; Emacs runs these: pyrefly and ty (eglot, Python; picked by
         ;; my-python-lsp-server), markitdown and trafilatura
         ;; (desktop-ai), prettier (apheleia: JSON, YAML), ocr
         ;; (open-code-review, C-c g r; also in the shell)
         pyrefly-bin ty-bin markitdown trafilatura prettier
         open-code-review-bin
         ;; orgnote-cli: OrgNote sync of the Emacs Desktop
         orgnote-cli
         ;; openspec: spec-driven changes (openspec/ in projects)
         openspec
         ;; claude (Claude Code CLI) in the shell; the same build that
         ;; the guix isolation of agents runs (home/secrets.scm)
         claude-agent-acp-bin
         ;; databricks (Go CLI) for work in the shell; the Emacs profile
         ;; carries the same package for dbx-el
         databricks-cli-bin
         ;; Emacs IDE: eask (Elisp packages), lexicon-cli (lexicon-org)
         eask lexicon-cli
         ;; sbt (with the sbtn native client); Java from use-java
         sbt-bin
         ;; llama-cli, llama-server, ... for the models of home/models.sexp
         llama-cpp-cpu-variants)))

(define (dconf-branch path)
  ;; "/org/gnome/desktop/interface/" → dconf/org-gnome-desktop-interface.ini.
  ;; The path is given, not derived from the file name: dconf names have
  ;; dashes of their own (settings-daemon, media-keys, input-sources).
  (let ((name (string-join (string-tokenize
                            path (char-set-complement (char-set #\/)))
                           "-")))
    (cons path
          (local-file (string-append %repo "/dconf/" name ".ini")
                      (string-append "dconf-" name ".ini")))))

(home-environment
 (packages %packages)
 (services
  (append
   %shell-services
   %emacs-services
   %config-services
   %flatpak-services
   %desktop-services
   %font-services
   %games-services
   %openmw-services
   %gnome-services
   %toolbox-services
   %secret-services
   %mcp-services
   %model-services
   (list
    ;; Emacs config lives outside the store, as a working copy in the
    ;; repository (emacs/ via git subtree; the path can be overridden)
    (service home-out-of-store-symlinks-service-type
             `((".emacs.d" . ,(or (getenv "SEM_EMACS_CONFIG")
                                  (string-append %repo "/emacs")))))
    (service home-systemd-service-type %user-services)
    (service home-dconf-service-type
             (map dconf-branch
                  '("/org/gnome/desktop/background/"
                    "/org/gnome/desktop/input-sources/"
                    "/org/gnome/desktop/interface/"
                    "/org/gnome/desktop/peripherals/"
                    "/org/gnome/desktop/wm/preferences/"
                    "/org/gnome/mutter/"
                    "/org/gnome/settings-daemon/plugins/media-keys/"
                    "/org/gnome/shell/")))
    (service home-toolchains-service-type
             (home-toolchains-configuration
              (toolchains
               (list (toolchain (kind "java") (version "11")
                                (packages (list (specification->package+output "openjdk@11:jdk"))))
                     (toolchain (kind "java") (version "17")
                                (packages (list (specification->package+output "openjdk@17:jdk"))))
                     (toolchain (kind "java") (version "21")
                                (packages (list (specification->package+output "openjdk@21:jdk"))))
                     (toolchain (kind "java") (version "25")
                                (packages (list (specification->package+output "openjdk@25:jdk"))))
                     (toolchain (kind "python") (version "3.12")
                                (packages (list python-standalone-3.12)))
                     (toolchain (kind "python") (version "3.15")
                                (packages (list python-standalone-3.15)))
                     (toolchain (kind "rust") (version "1.96")
                                (packages (list rust-bin-1.96)))
                     (toolchain (kind "rust") (version "1.81")
                                (packages (list rust-bin-1.81)))))
              (defaults '(("java" . "21") ("python" . "3.12")
                          ("rust" . "1.96")))))))))

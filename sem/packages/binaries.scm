;;; sem/packages/binaries.scm — prebuilt binaries from GitHub Releases.
;;;
;;; Shapes "static" and "fhs" (see sem/build/binary.scm).  The hash is the
;;; sha256 of the release asset (as `guix download` computes it); update with
;;;   guix time-machine -C channels.scm -- refresh -L /cfg -u <package>
;;; Versions here may deliberately lag behind: `refresh -u' bumps them.

(define-module (sem packages binaries)
  #:use-module (guix packages)
  #:use-module (guix download)
  #:use-module (guix git-download)
  #:use-module (guix build-system copy)
  #:use-module ((guix licenses) #:prefix license:)
  #:use-module (gnu packages base)
  #:use-module (gnu packages gcc)
  #:use-module (gnu packages elf)
  #:use-module (gnu packages bash)
  #:use-module (gnu packages compression)
  #:use-module (gnu packages xorg)
  #:use-module (gnu packages linux)
  #:use-module (gnu packages gtk)
  #:use-module (gnu packages cups)
  #:use-module (gnu packages glib)
  #:use-module (gnu packages xml)
  #:use-module (gnu packages gl)
  #:use-module (gnu packages vulkan)
  #:use-module (gnu packages fontutils)
  #:use-module (gnu packages nss)
  #:use-module (gnu packages freedesktop)
  #:use-module (gnu packages xdisorg)
  #:use-module (gnu packages tls)
  #:use-module (gnu packages java)
  #:use-module (gnu packages pulseaudio)
  #:use-module (gnu packages sdl)
  #:use-module (gnu packages python)
  #:use-module ((gnu packages gnome)
                #:select (libadwaita gsettings-desktop-schemas dconf))
  #:use-module ((gnu packages webkit) #:select (webkitgtk))
  #:use-module ((gnu packages gnupg) #:select (gnupg))
  #:use-module (guix gexp)
  #:use-module ((guix utils) #:select (substitute-keyword-arguments))
  #:use-module (sem build binary))

;;; ------------------------------------------------------------- static

(define-public ripgrep-bin
  (package
    (name "ripgrep-bin")
    (version "16.0.0")
    (source
     (origin
       (method url-fetch)
       (uri (github-release-uri "BurntSushi/ripgrep" version
                                "ripgrep-~a-x86_64-unknown-linux-musl.tar.gz"))
       (sha256
        (base32 "1l4zsadnza198v35x06x6rigbcv4dl38c04vla8a401wcjs8l9jl"))))
    (build-system copy-build-system)
    (arguments
     (static-binary-arguments
      '(("rg" "bin/")
        ("doc/rg.1" "share/man/man1/")
        ("complete/rg.bash" "share/bash-completion/completions/rg"))))
    (properties '((upstream-name . "ripgrep")))
    (supported-systems '("x86_64-linux"))
    (home-page "https://github.com/BurntSushi/ripgrep")
    (synopsis "Ripgrep (musl static build from GitHub Releases)")
    (description "Prebuilt static ripgrep binary from the upstream release.")
    (license (list license:unlicense license:expat))))

(define-public lazygit-bin
  (package
    (name "lazygit-bin")
    (version "0.68.0")
    (source
     (origin
       (method url-fetch)
       (uri (github-release-uri "jesseduffield/lazygit" version
                                "lazygit_~a_linux_x86_64.tar.gz" #:tag "v~a"))
       (sha256
        (base32 "192qgk6naa0axffhjf0afibjx11qkl036zwxsqfabxckw6qv5n56"))))
    (build-system copy-build-system)
    (arguments (static-binary-arguments '(("lazygit" "bin/"))))
    (properties '((upstream-name . "lazygit")))
    (supported-systems '("x86_64-linux"))
    (home-page "https://github.com/jesseduffield/lazygit")
    (synopsis "Lazygit (static Go build from GitHub Releases)")
    (description "Prebuilt static lazygit binary from the upstream release.")
    (license license:expat)))

(define-public gitleaks-bin
  (package
    (name "gitleaks-bin")
    (version "8.30.1")
    (source
     (origin
       (method url-fetch)
       (uri (github-release-uri "gitleaks/gitleaks" version
                                "gitleaks_~a_linux_x64.tar.gz" #:tag "v~a"))
       (sha256
        (base32 "1svh4hzppjp7yd0iy183f1aqvbq5s6x7q8wq1lmdcmx47v46y7sm"))))
    (build-system copy-build-system)
    (arguments (static-binary-arguments '(("gitleaks" "bin/"))))
    (properties '((upstream-name . "gitleaks")))
    (supported-systems '("x86_64-linux"))
    (home-page "https://github.com/gitleaks/gitleaks")
    (synopsis "Gitleaks (static Go build from GitHub Releases)")
    (description "Prebuilt static gitleaks binary from the upstream release.")
    (license license:expat)))

(define-public gh-bin
  (package
    (name "gh-bin")
    (version "2.107.0")
    (source
     (origin
       (method url-fetch)
       (uri (github-release-uri "cli/cli" version
                                "gh_~a_linux_amd64.tar.gz" #:tag "v~a"))
       (sha256
        (base32 "0w5jpfbdgpgjj274g5pmxg0ax44lkgjs93vghg5qrkr3sghpxx9z"))))
    (build-system copy-build-system)
    (arguments
     (static-binary-arguments '(("bin/gh" "bin/")
                                ("share/man" "share/man"))))
    (properties '((upstream-name . "gh")))
    (supported-systems '("x86_64-linux"))
    (home-page "https://cli.github.com")
    (synopsis "GitHub CLI (static Go build from GitHub Releases)")
    (description "Prebuilt static gh binary from the upstream release.")
    (license license:expat)))

;; GitHub's MCP server.  Runs only on the host, behind github-ro-mcp
;; (agents/github-ro-mcp): agents never see the token it holds.  The hash
;; was checked against the release's github-mcp-server_<v>_checksums.txt;
;; the release also has a SLSA provenance attestation (goreleaser.yml),
;; checkable with `gh attestation verify --repo github/github-mcp-server'.
(define-public github-mcp-server-bin
  (package
    (name "github-mcp-server-bin")
    (version "2.4.2")
    (source
     (origin
       (method url-fetch)
       (uri (github-release-uri "github/github-mcp-server" version
                                "github-mcp-server_Linux_x86_64.tar.gz"
                                #:tag "v~a"))
       (file-name (string-append "github-mcp-server-" version ".tar.gz"))
       (sha256
        (base32 "176scwfdyzrdf012q0131pgbn2qwihnp55n58nmpa4bi9d189827"))))
    (build-system copy-build-system)
    (arguments (static-binary-arguments '(("github-mcp-server" "bin/"))))
    (properties '((upstream-name . "github-mcp-server")))
    (supported-systems '("x86_64-linux"))
    (home-page "https://github.com/github/github-mcp-server")
    (synopsis "GitHub MCP server (static Go build from GitHub Releases)")
    (description "Prebuilt static github-mcp-server binary from the upstream
release.")
    (license license:expat)))

;; Babashka: the scripting language of bin/ (Clojure, so the scripts stay
;; a Lisp).  The hash was checked against the release's .sha256 file.
(define-public babashka-bin
  (package
    (name "babashka-bin")
    (version "1.13.232")
    (source
     (origin
       (method url-fetch)
       (uri (github-release-uri "babashka/babashka" version
                                "babashka-~a-linux-amd64-static.tar.gz"
                                #:tag "v~a"))
       (sha256
        (base32 "0wg5f4v6rnq2ys9rrfgrr62l14nm35y08kqmj5d6giindvjckyip"))))
    (build-system copy-build-system)
    (arguments (static-binary-arguments '(("bb" "bin/"))))
    (properties '((upstream-name . "babashka")))
    (supported-systems '("x86_64-linux"))
    (home-page "https://babashka.org")
    (synopsis "Babashka, native Clojure scripting (static build from GitHub Releases)")
    (description "Prebuilt static bb binary from the upstream release.")
    (license license:epl1.0)))

(define-public hugo-bin
  (package
    (name "hugo-bin")
    (version "0.172.4")
    (source
     (origin
       (method url-fetch)
       (uri (github-release-uri "gohugoio/hugo" version
                                "hugo_extended_~a_linux-amd64.tar.gz" #:tag "v~a"))
       (sha256
        (base32 "051am3wsdx3jwwyg6wjxn9hcz198x89ac4wzv3da1viq6cvw79g7"))))
    (build-system copy-build-system)
    (arguments (static-binary-arguments '(("hugo" "bin/"))))
    (properties '((upstream-name . "hugo")))
    (supported-systems '("x86_64-linux"))
    (home-page "https://gohugo.io")
    (synopsis "Hugo extended (static build from GitHub Releases)")
    (description "Prebuilt static Hugo extended binary from the upstream
release.")
    (license license:asl2.0)))

(define-public ruff-bin
  ;; Guix has ruff 0.13.1.
  (package
    (name "ruff-bin")
    (version "0.17.8")
    (source
     (origin
       (method url-fetch)
       (uri (github-release-uri "astral-sh/ruff" version
                                "ruff-x86_64-unknown-linux-musl.tar.gz"))
       (sha256
        (base32 "0vmr2lwnxfcqx3bqxmmsz4jgbqq8ir1q6rjw0ifdnn3nmk4zmmzx"))))
    (build-system copy-build-system)
    (arguments (static-binary-arguments '(("ruff" "bin/"))))
    (properties '((upstream-name . "ruff")))
    (supported-systems '("x86_64-linux"))
    (home-page "https://github.com/astral-sh/ruff")
    (synopsis "Ruff (musl static build from GitHub Releases)")
    (description "Prebuilt static ruff binary from the upstream release.")
    (license license:expat)))

(define-public ty-bin
  ;; Python type checker; Emacs (eglot) runs `ty server'.
  (package
    (name "ty-bin")
    (version "1.5.0")
    (source
     (origin
       (method url-fetch)
       (uri (github-release-uri "astral-sh/ty" version
                                "ty-x86_64-unknown-linux-musl.tar.gz"))
       (sha256
        (base32 "08q01az5dgh03z9js9lsld3qvh9y5mhf2gxaawb7iclrc86rlfay"))))
    (build-system copy-build-system)
    (arguments (static-binary-arguments '(("ty" "bin/"))))
    (properties '((upstream-name . "ty")))
    (supported-systems '("x86_64-linux"))
    (home-page "https://github.com/astral-sh/ty")
    (synopsis "Ty (musl static build from GitHub Releases)")
    (description "Prebuilt static ty binary from the upstream release.")
    (license license:expat)))

(define-public pyrefly-bin
  ;; Python type checker and language server; Emacs (eglot) runs
  ;; `pyrefly lsp'.
  (package
    (name "pyrefly-bin")
    (version "1.5.3")
    (source
     (origin
       (method url-fetch)
       (uri (github-release-uri "pyrefly-org/pyrefly" version
                                "pyrefly-linux-x86_64-musl.tar.gz"))
       (sha256
        (base32 "1jd0q6wgwn4pjyv5hf032f052x435vabdyqk2ikqrnrx0nw94abh"))))
    (build-system copy-build-system)
    (arguments (static-binary-arguments '(("pyrefly" "bin/"))))
    (properties '((upstream-name . "pyrefly")))
    (supported-systems '("x86_64-linux"))
    (home-page "https://pyrefly.org")
    (synopsis "Pyrefly (musl static build from GitHub Releases)")
    (description "Prebuilt static pyrefly binary from the upstream release.")
    (license license:expat)))

(define-public open-code-review-bin
  ;; Emacs Desktop (C-c g r) runs `ocr review'.  The npm package
  ;; @alibaba-group/open-code-review only wraps this static Go binary, so
  ;; the release binary is taken directly; `ocr' is its npm command name.
  (package
    (name "open-code-review-bin")
    (version "1.14.17")
    (source
     (origin
       (method url-fetch)
       (uri (github-release-uri "alibaba/open-code-review" version
                                "opencodereview-linux-amd64" #:tag "v~a"))
       (file-name (string-append "opencodereview-" version))
       (sha256
        (base32 "0fnjahbj0k1di5rkcrkvf3yvh0z9q64qkm8gv0zadvax6q7va130"))))
    (build-system copy-build-system)
    (arguments
     (list
      #:install-plan ''(("opencodereview" "bin/"))
      #:strip-binaries? #f                ;hash = the release binary
      #:phases
      #~(modify-phases %standard-phases
          (replace 'unpack
            (lambda* (#:key source #:allow-other-keys)
              (copy-file source "opencodereview")
              (chmod "opencodereview" #o555)))
          ;; bin/ocr (the npm command name) adds a default token budget
          ;; to LLM runs: a runaway review is stopped by the budget, not
          ;; by the bill.  Cobra takes flags after positionals, so the
          ;; flag is appended.
          (add-after 'install 'wrap-ocr
            (lambda _
              (let ((ocr (string-append #$output "/bin/ocr")))
                (call-with-output-file ocr
                  (lambda (port)
                    (format port "#!~a~%real=~a~%~a"
                            #$(file-append bash-minimal "/bin/sh")
                            (string-append #$output "/bin/opencodereview")
                            "\
# Default token budget of LLM runs (review, scan):
# OCR_MAX_TOKENS_BUDGET, unset or 0 = none.
# An explicit --max-tokens-budget is left alone.
budget=${OCR_MAX_TOKENS_BUDGET:-0}
sub=
skip=
for a do
  if [ -n \"$skip\" ]; then skip=; continue; fi
  case $a in
    --max-tokens-budget|--max-tokens-budget=*|--) budget=0 ;;
    --color) skip=1 ;;
    -*) ;;
    *) [ -n \"$sub\" ] || sub=$a ;;
  esac
done
case $sub:$budget in
  review:0|r:0|scan:0) ;;
  review:*|r:*|scan:*) exec \"$real\" \"$@\" --max-tokens-budget \"$budget\" ;;
esac
exec \"$real\" \"$@\"
")))
                (chmod ocr #o555)))))))
    (properties '((upstream-name . "open-code-review")))
    (supported-systems '("x86_64-linux"))
    (home-page "https://github.com/alibaba/open-code-review")
    (synopsis "Open Code Review CLI (static build from GitHub Releases)")
    (description "Prebuilt static open-code-review binary (@code{ocr},
@code{opencodereview}) from the upstream release.  @code{ocr} passes
@code{--max-tokens-budget $OCR_MAX_TOKENS_BUDGET} to @code{review} and
@code{scan} unless the command line has its own.")
    (license license:asl2.0)))

(define-public eca-bin
  ;; ECA (Editor Code Assistant) server for eca-emacs: Emacs runs `eca
  ;; server' from the profile instead of downloading it (eca-custom-command
  ;; in emacs/modules/tools-ai.el).  GraalVM native image, static.
  (package
    (name "eca-bin")
    (version "0.182.0")
    (source
     (origin
       (method url-fetch)
       (uri (github-release-uri "editor-code-assistant/eca" version
                                "eca-native-static-linux-amd64.zip"))
       (sha256
        (base32 "05kh10zhbv7rd19iiz1v320xgwikh711m8by42imx8wlhpgrn955"))))
    (build-system copy-build-system)
    (arguments (static-binary-arguments '(("eca" "bin/"))))
    (native-inputs (list unzip))
    (properties '((upstream-name . "eca")))
    (supported-systems '("x86_64-linux"))
    (home-page "https://eca.dev")
    (synopsis "ECA server (static build from GitHub Releases)")
    (description "Prebuilt static server of ECA (Editor Code Assistant), the
editor-agnostic AI pair-programming protocol and server.")
    (license license:asl2.0)))

(define-public cargo-zigbuild-bin
  ;; Runs `zig' and `cargo' from PATH (zig from Guix, cargo from use-rust).
  (package
    (name "cargo-zigbuild-bin")
    (version "0.25.1")
    (source
     (origin
       (method url-fetch)
       (uri (github-release-uri "rust-cross/cargo-zigbuild" version
                                "cargo-zigbuild-x86_64-unknown-linux-musl.tar.xz"
                                #:tag "v~a"))
       (sha256
        (base32 "05b7pczpy29gllmgwgknhg811fmh9lhxzxaxb0iniw4zi29b7910"))))
    (build-system copy-build-system)
    (arguments (static-binary-arguments '(("cargo-zigbuild" "bin/"))))
    (properties '((upstream-name . "cargo-zigbuild")))
    (supported-systems '("x86_64-linux"))
    (home-page "https://github.com/rust-cross/cargo-zigbuild")
    (synopsis "Cargo-zigbuild (musl static build from GitHub Releases)")
    (description "Prebuilt static cargo-zigbuild binary from the upstream
release: cargo builds linked with zig as the linker.")
    (license license:expat)))

(define-public mdbook-bin
  ;; 0.4: the preprocessor protocol of mdbook-image-size (mdbook ^0.4) and
  ;; mdbook-footnote 0.1; mdbook 0.5 changed the book JSON.  Used through
  ;; `mdbook' in (sem packages devtools), which adds the plugins.
  (package
    (name "mdbook-bin")
    (version "0.4.52")
    (source
     (origin
       (method url-fetch)
       (uri (github-release-uri "rust-lang/mdBook" version
                                "mdbook-v~a-x86_64-unknown-linux-musl.tar.gz"
                                #:tag "v~a"))
       (sha256
        (base32 "0v2caakhv3bwm011xp5jg5246l0hlijiag40zcbf1nal6yzxlsy9"))))
    (build-system copy-build-system)
    (arguments (static-binary-arguments '(("mdbook" "bin/"))))
    (properties '((upstream-name . "mdBook")))
    (supported-systems '("x86_64-linux"))
    (home-page "https://rust-lang.github.io/mdBook/")
    (synopsis "MdBook (musl static build from GitHub Releases)")
    (description "Prebuilt static mdbook binary from the upstream release.")
    (license license:mpl2.0)))

;;; ---------------------------------------------------------------- fhs

(define-public duckdb-bin
  (package
    (name "duckdb-bin")
    (version "2.0.1")
    (source
     (origin
       (method url-fetch)
       (uri (github-release-uri "duckdb/duckdb" version
                                "duckdb-cli-linux-amd64.tar.gz" #:tag "v~a"))
       (sha256
        (base32 "1jjy5fcjr3q4bx8cg1f0bij4x4f9jsbjqi04m50lx7nkwj5jcxmn"))))
    (build-system copy-build-system)
    (arguments
     (fhs-binary-arguments '(("duckdb" "bin/"))
                           (list glibc (list gcc "lib"))
                           #:smoke-test '("bin/duckdb" "-no-agent" "-c" "select 42")))
    (native-inputs (list patchelf))
    (inputs (list glibc (list gcc "lib")))
    (properties '((upstream-name . "duckdb")))
    (supported-systems '("x86_64-linux"))
    (home-page "https://duckdb.org")
    (synopsis "DuckDB CLI (glibc build from GitHub Releases, patchelf)")
    (description "Prebuilt dynamic DuckDB binary, relinked against glibc and
libstdc++ from the store.")
    (license license:expat)))

(define-public uv-bin
  (package
    (name "uv-bin")
    (version "0.13.15")
    (source
     (origin
       (method url-fetch)
       (uri (github-release-uri "astral-sh/uv" version
                                "uv-x86_64-unknown-linux-gnu.tar.gz"))
       (sha256
        (base32 "1ayfglzd02fjqssq198l4x0zj9b5vqwixbickcc7gygw349ixzhb"))))
    (build-system copy-build-system)
    (arguments
     (fhs-binary-arguments '(("uv" "bin/") ("uvx" "bin/"))
                           (list glibc (list gcc "lib"))
                           #:smoke-test '("bin/uv" "--version")))
    (native-inputs (list patchelf))
    (inputs (list glibc (list gcc "lib")))
    (properties '((upstream-name . "uv")))
    (supported-systems '("x86_64-linux"))
    (home-page "https://github.com/astral-sh/uv")
    (synopsis "Uv (glibc build from GitHub Releases, patchelf)")
    (description "Prebuilt dynamic uv binary, relinked against glibc from the
store.")
    (license (list license:asl2.0 license:expat))))

;;; ------------------------------------------------------------- agents

(define-public claude-agent-acp-bin
  ;; The ACP adapter of Claude Code for Emacs agent-shell, with the Claude
  ;; Code CLI it drives (the release ships both; this `claude' is 2.1.347).
  ;; Both are Bun single-file executables: their code sits after the ELF
  ;; image.  Only the interpreter is changed: --set-rpath rewrites the file
  ;; and `claude' then dies with SIGSEGV.  No RUNPATH is needed: the store
  ;; glibc's loader finds libc, libm, libdl, libpthread and librt in its
  ;; own directory.
  (package
    (name "claude-agent-acp-bin")
    (version "0.118.1")
    (source
     (origin
       (method url-fetch)
       (uri (github-release-uri "agentclientprotocol/claude-agent-acp" version
                                "claude-agent-acp-linux-x64.tar.gz"
                                #:tag "v~a"))
       (sha256
        (base32 "1lv8np30w5yinvv6pgpnfzgihmn9p0lpvgqlmjrf5d6hk37qfg40"))))
    (build-system copy-build-system)
    (arguments
     (list
      #:install-plan ''(("claude-agent-acp" "bin/") ("claude" "bin/"))
      #:strip-binaries? #f              ;the code is appended to the ELF
      #:validate-runpath? #f            ;no RUNPATH on purpose, see above
      #:phases
      #~(modify-phases %standard-phases
          (add-after 'install 'set-interpreter
            (lambda* (#:key inputs outputs #:allow-other-keys)
              (let ((ld (search-input-file inputs "lib/ld-linux-x86-64.so.2")))
                (for-each (lambda (f)
                            (invoke "patchelf" "--set-interpreter" ld
                                    (string-append (assoc-ref outputs "out")
                                                   "/bin/" f)))
                          '("claude-agent-acp" "claude")))))
          (add-after 'set-interpreter 'smoke-test
            (lambda* (#:key outputs #:allow-other-keys)
              ;; `claude --version' writes its state under $HOME.
              (setenv "HOME" (getcwd))
              (for-each (lambda (f)
                          (invoke (string-append (assoc-ref outputs "out")
                                                 "/bin/" f)
                                  "--version"))
                        '("claude-agent-acp" "claude")))))))
    (native-inputs (list patchelf))
    (inputs (list glibc))
    (properties '((upstream-name . "claude-agent-acp")))
    (supported-systems '("x86_64-linux"))
    (home-page "https://github.com/agentclientprotocol/claude-agent-acp")
    (synopsis "Claude Code ACP adapter and CLI (Bun builds from GitHub Releases)")
    (description "Prebuilt @code{claude-agent-acp}, the Agent Client Protocol
adapter of Claude Code, together with the @code{claude} CLI of the same
release, relinked to the store glibc loader.")
    ;; The adapter is Apache 2.0; the bundled Claude Code CLI is
    ;; proprietary (Anthropic's commercial terms).
    (license (list license:asl2.0
                   (license:non-copyleft
                    "https://www.anthropic.com/legal/commercial-terms"
                    "Claude Code: proprietary")))))

;;; ----------------------------------------------------- CLIs for Emacs

(define-public databricks-cli-bin
  (package
    (name "databricks-cli-bin")
    (version "1.33.0")
    (source
     (origin
       (method url-fetch)
       (uri (github-release-uri "databricks/cli" version
                                "databricks_cli_~a_linux_amd64.tar.gz"
                                #:tag "v~a"))
       (sha256
        (base32 "14r9pq9jjzxmn50xl07pn9xldzc005l9bpn57h1pivjnk41lhfvc"))))
    (build-system copy-build-system)
    (arguments (static-binary-arguments '(("databricks" "bin/"))))
    (properties '((upstream-name . "databricks_cli")))
    (supported-systems '("x86_64-linux"))
    (home-page "https://github.com/databricks/cli")
    (synopsis "Databricks CLI (static Go build from GitHub Releases)")
    (description "Prebuilt static Databricks CLI binary, needed by dbx-el.")
    (license (license:non-copyleft
              "https://github.com/databricks/cli/blob/main/LICENSE"))))

;; sbt for Scala builds in the shell.  The release carries the launcher
;; script, sbt-launch.jar and sbtn, the static native client (GraalVM
;; native-image) that the script prefers.  sbt itself (the version a
;; project names in project/build.properties) is fetched by the launcher
;; at run time, as with any sbt install.  Java comes from the environment
;; (JAVA_HOME or PATH: use-java / sdk use java); sbt 2 needs Java 17+.
;; The hash matches the release asset digest on GitHub.
(define-public sbt-bin
  (package
    (name "sbt-bin")
    (version "2.1.4")
    (source
     (origin
       (method url-fetch)
       (uri (github-release-uri "sbt/sbt" version "sbt-~a.tgz" #:tag "v~a"))
       (sha256
        (base32 "01alv3ic132cw5lggd7i2wyhbfl2n63j4kz0xnqmxl172v5pyxhv"))))
    (build-system copy-build-system)
    (arguments
     (substitute-keyword-arguments
         (static-binary-arguments
          '(("bin/sbt" "share/sbt/bin/")
            ("bin/sbt-launch.jar" "share/sbt/bin/")
            ("bin/sbtn-x86_64-pc-linux" "share/sbt/bin/")
            ("conf" "share/sbt/conf")
            ("LICENSE" "share/doc/sbt/")
            ("NOTICE" "share/doc/sbt/")))
       ((#:phases phases)
        #~(modify-phases #$phases
            (add-after 'install 'link-commands
              (lambda* (#:key inputs outputs #:allow-other-keys)
                (let* ((out (assoc-ref outputs "out"))
                       (home (string-append out "/share/sbt"))
                       (bin (string-append out "/bin")))
                  (mkdir-p bin)
                  ;; A script, not a symlink: the launcher finds
                  ;; sbt-launch.jar and sbtn next to its own path.
                  (call-with-output-file (string-append bin "/sbt")
                    (lambda (port)
                      (format port "#!~a~%exec ~a/bin/sbt \"$@\"~%"
                              (search-input-file inputs "bin/bash") home)))
                  (chmod (string-append bin "/sbt") #o555)
                  (symlink (string-append home "/bin/sbtn-x86_64-pc-linux")
                           (string-append bin "/sbtn")))))))))
    (inputs (list bash-minimal))
    (properties '((upstream-name . "sbt")))
    (supported-systems '("x86_64-linux"))
    (home-page "https://www.scala-sbt.org")
    (synopsis "sbt build tool launcher with the static sbtn client")
    (description "The sbt launcher script, sbt-launch.jar and sbtn, the
native thin client, from the upstream release.")
    (license license:asl2.0)))

(define-public lbug-cli-bin
  (package
    (name "lbug-cli-bin")
    (version "0.24.0")
    (source
     (origin
       (method url-fetch)
       (uri (github-release-uri "LadybugDB/ladybug" version
                                "lbug_cli-linux-x86_64.tar.gz" #:tag "v~a"))
       (sha256
        (base32 "1ac7yfdh9qzz38kgzjfbn5kkhij7pa1dnc27iwv4firnjgr11f46"))))
    (build-system copy-build-system)
    (arguments
     (fhs-binary-arguments '(("lbug" "bin/"))
                           (list glibc (list gcc "lib") openssl)
                           #:smoke-test '("bin/lbug" "--version")))
    (native-inputs (list patchelf))
    (inputs (list glibc (list gcc "lib") openssl))
    (properties '((upstream-name . "lbug_cli")))
    (supported-systems '("x86_64-linux"))
    (home-page "https://github.com/LadybugDB/ladybug")
    (synopsis "LadybugDB CLI (glibc build from GitHub Releases, patchelf)")
    (description "Prebuilt CLI binary for the LadybugDB graph database (a Kuzu
fork), needed by org-roam-lbug.")
    (license license:expat)))

(define-public hardwood-cli-bin
  (package
    (name "hardwood-cli-bin")
    ;; 1.1.0.CR2 rather than 1.0.1.Final: the native image of 1.0.1 cannot
    ;; read LZ4_RAW pages (ClassNotFoundException for the pure-Java LZ4
    ;; fallback).
    (version "1.1.0.CR2")
    (source
     (origin
       (method url-fetch)
       (uri (github-release-uri "hardwood-hq/hardwood" version
                                "hardwood-cli-~a-linux-x86_64.tar.gz" #:tag "v~a"))
       (sha256
        (base32 "15p2iclfg4ssw5ji5b3mx5qnfr6f1m1jn2ry58laavrnbbgarqh3"))))
    (build-system copy-build-system)
    (arguments
     (fhs-binary-arguments
      '(("bin/hardwood" "bin/")
        ("bin/hardwood_completion" "share/bash-completion/completions/hardwood")
        ("bin/hardwood_completion.zsh" "share/zsh/site-functions/_hardwood")
        ("bin/hardwood_completion.fish" "share/fish/vendor_completions.d/hardwood.fish"))
      (list glibc zlib)))
    ;; No smoke test: every run first extracts the native zstd library to a
    ;; temp file, and in the daemon's build chroot the native image's
    ;; SecureRandom fails ("NativePRNG not available"; it reads /dev/random
    ;; and /dev/urandom).  Outside the chroot `hardwood --version' works.
    (native-inputs (list patchelf))
    (inputs (list glibc zlib))
    (properties '((upstream-name . "hardwood-cli")))
    (supported-systems '("x86_64-linux"))
    (home-page "https://hardwood.dev")
    (synopsis "Hardwood CLI for Parquet files (native build from GitHub Releases)")
    (description "Prebuilt GraalVM native binary of the Hardwood command line
tool, which inspects and converts Parquet files, relinked against glibc and
zlib from the store.")
    (license license:asl2.0)))

;;; ------------------------------------------------------------- shell

(define-public bash-preexec
  ;; Needed by atuin (bash); not in the main Guix channel.
  (package
    (name "bash-preexec")
    (version "0.7.0")
    (source
     (origin
       (method git-fetch)
       (uri (git-reference
             (url "https://github.com/rcaloras/bash-preexec")
             (commit version)))
       (file-name (git-file-name name version))
       (sha256
        (base32 "1kapcd1nqwj3jnr9ibq1vkf3a70gy7xmjfxhvljwn08haj8ijxzz"))))
    (build-system copy-build-system)
    (arguments
     (list #:install-plan
           ''(("bash-preexec.sh" "share/bash-preexec/"))))
    (home-page "https://github.com/rcaloras/bash-preexec")
    (synopsis "Preexec and precmd hooks for Bash")
    (description "Preexec/precmd hooks for Bash, as in Zsh (needed by atuin).")
    (license license:expat)))

;;; ----------------------------------------------------------- AppImage

(define-public opencomic-appimage
  (package
    (name "opencomic-appimage")
    (version "2.0.1")
    (source
     (origin
       (method url-fetch)
       (uri (github-release-uri "ollm/OpenComic" version
                                "OpenComic-~a.AppImage" #:tag "v~a"))
       (sha256
        (base32 "1xpgmn4vm6djlxy95vc922rzdhc8fhgcfak3d4ps6drk8i9pl5i2"))))
    (build-system copy-build-system)
    (arguments
     ;; Electron: the libraries of its DT_NEEDED entries, plus those it
     ;; loads with dlopen (GL, Wayland).  The bundled usr/lib (old
     ;; appindicator, gconf) stays unused.
     (appimage-arguments
      "opencomic"
      (list glibc (list gcc "lib") libx11 libxcomposite libxdamage libxext
            libxfixes libxrandr alsa-lib at-spi2-core cairo cups-minimal dbus
            expat mesa glib gtk+ gdk-pixbuf nspr (file-append nss "/lib/nss")
            pango eudev wayland libxcb libxkbcommon)
      #:extra-rpath '("." "usr/lib")
      #:desktop-file "org.opencomic.app.desktop"
      #:icon "opencomic.png"))
    (native-inputs (list patchelf squashfs-tools))
    (inputs (list glibc (list gcc "lib") libx11 libxcomposite libxdamage
                  libxext libxfixes libxrandr alsa-lib at-spi2-core cairo
                  cups-minimal dbus expat mesa glib gtk+ gdk-pixbuf nspr nss
                  pango eudev wayland libxcb libxkbcommon bash-minimal))
    (properties '((upstream-name . "OpenComic")))
    (supported-systems '("x86_64-linux"))
    (home-page "https://github.com/ollm/OpenComic")
    (synopsis "OpenComic comic and manga reader (AppImage from GitHub Releases)")
    (description "The OpenComic AppImage (Electron), extracted and relinked
against store libraries, with the .desktop file and icon installed.")
    (license license:gpl3+)))

(define-public gephi-bin
  (package
    (name "gephi-bin")
    (version "0.11.4")
    (source
     (origin
       (method url-fetch)
       (uri (github-release-uri "gephi/gephi" version
                                "gephi-~a-linux-x64.tar.gz" #:tag "v~a"))
       (sha256
        (base32 "0wvpzjy5cxb57nvr2vylxqy5zz5vrjy3hfz5p4pzya36l7ag3wbf"))))
    (build-system copy-build-system)
    (arguments
     (list
      ;; A pure Java (NetBeans platform) application: the bundled JRE is
      ;; dropped for openjdk@17 from Guix.  JOGL unpacks its natives at run
      ;; time and loads libGL with dlopen, hence LD_LIBRARY_PATH.  No
      ;; wrap-program: the launcher reads etc/$(basename $0).conf (with
      ;; --branding gephi), and a renamed .gephi-real starts the bare
      ;; NetBeans Platform.  The conf is sourced by the launcher, so the
      ;; variable is exported from there.
      #:install-plan
      #~'(("." "share/gephi"
           #:exclude-regexp ("^\\./jre-x64/" "\\.exe$" "^\\./flathub/")))
      #:phases
      #~(modify-phases %standard-phases
          (add-after 'install 'use-guix-jdk
            (lambda _
              (let ((dir (string-append #$output "/share/gephi")))
                (substitute* (string-append dir "/etc/gephi.conf")
                  (("^jdkhome=.*")
                   (string-append "jdkhome=\"" #$(this-package-input "openjdk")
                                  "\"\n"
                                  "export LD_LIBRARY_PATH=\""
                                  #$(this-package-input "mesa") "/lib"
                                  "${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}\"\n")))
                (mkdir-p (string-append #$output "/bin"))
                (symlink (string-append dir "/bin/gephi")
                         (string-append #$output "/bin/gephi"))
                (install-file "flathub/org.gephi.Gephi.desktop"
                              (string-append #$output "/share/applications"))
                (substitute* (string-append
                              #$output "/share/applications/org.gephi.Gephi.desktop")
                  (("^Exec=gephi") (string-append "Exec=" #$output "/bin/gephi")))
                (let ((icons (string-append #$output
                                            "/share/icons/hicolor/512x512/apps")))
                  (mkdir-p icons)
                  (copy-file "flathub/gephi.png"
                             (string-append icons "/org.gephi.Gephi.png")))))))))
    (inputs (list openjdk17 mesa bash-minimal))
    (supported-systems '("x86_64-linux"))
    (home-page "https://gephi.org")
    (synopsis "Gephi graph visualization platform (release tarball, Guix JDK)")
    (description "The Gephi release for Linux with its bundled JRE replaced by
OpenJDK 17 from Guix.")
    (license license:gpl3)))

;; PhotoCraft draws with wgpu/winit: the binary links only libc and
;; libgcc_s and dlopens the windowing and GPU libraries at run time.  dlopen
;; from the executable honours its RUNPATH, so those libraries go there.
(define %photocraft-libs
  (list glibc (list gcc "lib") libx11 libxcursor libxi libxcb libxkbcommon
        wayland mesa vulkan-loader dbus fontconfig))

(define-public photocraft-bin
  (package
    (name "photocraft-bin")
    (version "0.24.6")
    (source
     (origin
       (method url-fetch)
       (uri (github-release-uri "storytold/photocraft" version
                                "photocraft-~a-linux-x86_64.tar.gz" #:tag "v~a"))
       (sha256
        (base32 "0nbql8sjd07mfl4vfwvkfm7mks0i4smzmv288g1a708lvya2bzml"))))
    (build-system copy-build-system)
    (arguments
     (fhs-binary-arguments
      '(("bin" "bin") ("share" "share"))
      %photocraft-libs
      #:smoke-test '("bin/photocraft-cli" "--version")))
    (native-inputs (list patchelf))
    (inputs %photocraft-libs)
    (supported-systems '("x86_64-linux"))
    (home-page "https://github.com/storytold/photocraft")
    (synopsis "PhotoCraft photo editor (prebuilt release)")
    (description "PhotoCraft, a photo editor for layered documents (PSD,
OpenRaster, Krita) written in Rust, with its @command{photocraft-cli}
companion.  The upstream release binaries, patched to run on Guix.")
    (license (list license:expat license:asl2.0))))

;; Penguin Mail: GTK 4 + libadwaita + WebKitGTK 6.0, built upstream on
;; Ubuntu 26.04 (glibc 2.39).  The pin's gtk 4.22, libadwaita 1.8 and
;; webkitgtk 2.50 (the 6.0 API) cover what the binary links.
(define %penguin-mail-libs
  (list glibc (list gcc "lib") webkitgtk gtk libadwaita pango gdk-pixbuf
        cairo graphene glib))

(define-public penguin-mail-bin
  (package
    (name "penguin-mail-bin")
    (version "1.1.3")
    (source
     (origin
       (method url-fetch)
       (uri (github-release-uri "c9dev/penguin-mail" version
                                "penguin-mail-~a-x86_64.tar.gz" #:tag "v~a"))
       (sha256
        (base32 "15mnkc4955bhd5q61i5c6ayrcjyhlampb20pf7gdb3ip9q7zhggj"))))
    (build-system copy-build-system)
    (arguments
     (substitute-keyword-arguments
         (fhs-binary-arguments
          ;; The ELFs go below a directory named "target": a copy run from
          ;; there counts as a cargo build, for which the in-app updater
          ;; (app/src/update/install.rs, method_for) is off.  Otherwise it
          ;; would download each release and try to unpack it into this
          ;; read-only store path.  Updates come from `guix refresh -u'.
          '(("bin" "libexec/penguin-mail/target") ("share" "share"))
          %penguin-mail-libs
          #:smoke-test '("libexec/penguin-mail/target/penguin-mail-cli"
                         "--version"))
       ((#:phases phases)
        #~(modify-phases #$phases
            (add-after 'smoke-test 'wrap
              (lambda _
                (let ((target (string-append #$output
                                             "/libexec/penguin-mail/target"))
                      (bin (string-append #$output "/bin")))
                  ;; OpenPGP: the app runs the first `gpg' on PATH, with
                  ;; the user's ~/.gnupg.  The same GnuPG as git's
                  ;; gpg.program (home/secrets.scm), whose gpg-agent has
                  ;; the pinentry configured there.  GSettings: GTK's own
                  ;; schemas and the desktop's (clock format) through the
                  ;; dconf backend.
                  (wrap-program (string-append target "/penguin-mail")
                    `("PATH" ":" prefix
                      (,(string-append #$(this-package-input "gnupg") "/bin")))
                    `("PENGUIN_MAIL_LOCALE_DIR" =
                      (,(string-append #$output "/share/locale")))
                    `("XDG_DATA_DIRS" ":" prefix
                      (,(string-append #$(this-package-input "gtk") "/share")
                       ,(string-append
                         #$(this-package-input "gsettings-desktop-schemas")
                         "/share")))
                    `("GIO_EXTRA_MODULES" ":" prefix
                      (,(string-append #$(this-package-input "dconf")
                                       "/lib/gio/modules"))))
                  (mkdir-p bin)
                  (for-each (lambda (name)
                              (symlink (string-append target "/" name)
                                       (string-append bin "/" name)))
                            '("penguin-mail" "penguin-mail-cli"))
                  ;; The entry starts `penguin-mail' from PATH; name the
                  ;; store file, as the other desktop entries here do.
                  (substitute* (string-append
                                #$output "/share/applications/"
                                "io.github.c9dev.PenguinMail.desktop")
                    (("^Exec=penguin-mail")
                     (string-append "Exec=" bin "/penguin-mail"))))))))))
    (native-inputs (list patchelf))
    (inputs (append %penguin-mail-libs
                    (list gsettings-desktop-schemas dconf gnupg bash-minimal)))
    (properties '((upstream-name . "penguin-mail")))
    (supported-systems '("x86_64-linux"))
    (home-page "https://github.com/c9dev/penguin-mail")
    (synopsis "Penguin Mail mail and calendar client (prebuilt release)")
    (description "Penguin Mail, a GTK 4 mail and calendar client written in
Rust (IMAP, SMTP, JMAP, Gmail, Microsoft 365; OpenPGP through GnuPG), with
its @command{penguin-mail-cli} companion.  The upstream release tarball,
relinked against store libraries; its in-app updater stays off.")
    (license license:gpl3+)))

(define %vesktop-libs
  ;; glibc first (patchelf-phase); nss's libraries live in lib/nss.
  (list glibc (list gcc "lib") libx11 libxcomposite libxdamage libxext
        libxfixes libxrandr alsa-lib at-spi2-core cairo cups-minimal dbus
        expat mesa glib gtk+ gdk-pixbuf nspr (file-append nss "/lib/nss")
        pango eudev wayland libxcb libxkbcommon pulseaudio))

(define %vesktop-icon
  (origin
    (method url-fetch)
    (uri "https://raw.githubusercontent.com/Vencord/Vesktop/v1.7.2/build/icon.svg")
    (file-name "vesktop-icon-1.7.2.svg")
    (sha256 (base32 "0zxyfnd96arw9mimyh0cs4jp1szg5ni2dyypfw2q0vy8nfyrs3vx"))))

(define-public vesktop-bin
  (package
    (name "vesktop-bin")
    (version "1.7.2")
    (source
     (origin
       (method url-fetch)
       (uri (github-release-uri "Vencord/Vesktop" version
                                "vesktop-~a.tar.gz" #:tag "v~a"))
       (sha256
        (base32 "03nmlzckpbdv0iz2q570390z8wln6xq1qxbb4a8xj0inb7cp70s8"))))
    (build-system copy-build-system)
    (arguments
     (list
      ;; Electron from the release tarball, relinked against store
      ;; libraries.  Libraries Chromium opens with dlopen (GL, Wayland,
      ;; PulseAudio for voice) are on RUNPATH too; the tarball has no
      ;; .desktop file or icon, so both are added here.
      #:install-plan #~'(("." "share/vesktop"))
      #:strip-binaries? #f
      #:validate-runpath? #f
      #:modules `((guix build copy-build-system) ,@%elf-modules)
      #:phases
      #~(modify-phases %standard-phases
          (add-after 'install 'patchelf
            #$(patchelf-phase %vesktop-libs #:extra-rpath '("share/vesktop")))
          (add-after 'patchelf 'install-launcher
            (lambda _
              (let ((apps (string-append #$output "/share/applications"))
                    (icons (string-append #$output "/share/icons/hicolor/scalable/apps")))
                (mkdir-p (string-append #$output "/bin"))
                (symlink (string-append #$output "/share/vesktop/vesktop")
                         (string-append #$output "/bin/vesktop"))
                (mkdir-p icons)
                (copy-file #$%vesktop-icon (string-append icons "/vesktop.svg"))
                (mkdir-p apps)
                (call-with-output-file (string-append apps "/vesktop.desktop")
                  (lambda (port)
                    (format port "[Desktop Entry]
Name=Vesktop
GenericName=Internet Messenger
Comment=Discord client with Vencord
Exec=~a/bin/vesktop %U
Icon=vesktop
Type=Application
Categories=Network;InstantMessaging;Chat;
StartupWMClass=vesktop
Keywords=discord;vencord;electron;chat;
" #$output)))))))))
    (native-inputs (list patchelf))
    (inputs (cons bash-minimal
                  (map (lambda (lib) (if (file-append? lib) nss lib)) %vesktop-libs)))
    (properties '((upstream-name . "vesktop")))
    (supported-systems '("x86_64-linux"))
    (home-page "https://github.com/Vencord/Vesktop")
    (synopsis "Vesktop Discord client (Electron tarball from GitHub Releases)")
    (description "Vesktop, a Discord desktop client with Vencord built in: the
upstream Electron build, relinked against store libraries, with a .desktop
file and icon.")
    (license license:gpl3)))

(define-public mindustry-bin
  (package
    (name "mindustry-bin")
    (version "160.8")
    (source
     (origin
       (method url-fetch)
       (uri (github-release-uri "Anuken/Mindustry" version
                                "Mindustry.jar" #:tag "v~a"))
       (file-name (string-append "Mindustry-" version ".jar"))
       (sha256
        (base32 "1wjja68d0zdka3l0vm4h358yi3gffys0avj54d4ah8ah3n9dmmkd"))))
    (build-system copy-build-system)
    (arguments
     (list
      ;; The jar unpacks its natives (libarc, libsdl-arc) at run time; they
      ;; need SDL2, libGL and libstdc++, given through LD_LIBRARY_PATH.
      #:phases
      #~(modify-phases %standard-phases
          (replace 'unpack
            (lambda* (#:key source #:allow-other-keys)
              (invoke "unzip" "-q" source "icons/icon.png")))
          (replace 'install
            (lambda* (#:key source #:allow-other-keys)
              (let ((jar (string-append #$output "/share/mindustry/Mindustry.jar"))
                    (bin (string-append #$output "/bin/mindustry"))
                    (apps (string-append #$output "/share/applications"))
                    (icons (string-append #$output "/share/icons/hicolor/256x256/apps")))
                (mkdir-p (dirname jar))
                (copy-file source jar)
                (mkdir-p (dirname bin))
                (call-with-output-file bin
                  (lambda (port)
                    (format port "#!~a/bin/sh~%exec ~a/bin/java -jar ~a \"$@\"~%"
                            #$(this-package-input "bash-minimal")
                            #$(this-package-input "openjdk") jar)))
                (chmod bin #o555)
                (wrap-program bin
                  `("LD_LIBRARY_PATH" prefix
                    ,(map (lambda (dir) (string-append dir "/lib"))
                          (list #$(this-package-input "sdl2")
                                #$(this-package-input "mesa")
                                #$gcc:lib))))
                (mkdir-p icons)
                (copy-file "icons/icon.png" (string-append icons "/mindustry.png"))
                (mkdir-p apps)
                (call-with-output-file (string-append apps "/mindustry.desktop")
                  (lambda (port)
                    (format port "[Desktop Entry]
Name=Mindustry
Comment=Factory-building tower defense game
Exec=~a
Icon=mindustry
Type=Application
Categories=Game;StrategyGame;
" bin)))))))))
    (native-inputs (list unzip))
    (inputs (list openjdk21 sdl2 mesa (list gcc "lib") bash-minimal))
    (supported-systems '("x86_64-linux"))
    (home-page "https://mindustrygame.github.io")
    (synopsis "Mindustry game (release jar, Guix OpenJDK 21)")
    (description "The Mindustry desktop release jar, started with OpenJDK 21
from Guix, with SDL2 and Mesa for its native libraries.")
    (license license:gpl3)))

(define-public jdtls-bin
  ;; Eclipse publishes JDT LS on download.eclipse.org, whose
  ;; "Cache-Control: max-age=8m" header the Guile HTTP client rejects, and
  ;; the source build needs the network (Tycho).  The VS Code extension
  ;; redhat.java on Open VSX bundles the same server build; its version is
  ;; the extension's (1.59.0 carries JDT LS 1.64.0).
  (package
    (name "jdtls-bin")
    (version "1.59.0")
    (source
     (origin
       (method url-fetch)
       (uri (string-append "https://open-vsx.org/api/redhat/java/" version
                           "/file/redhat.java-" version ".vsix"))
       (sha256
        (base32 "0wajq3cjc5ahnfls43cdm1h6pn1g4kz712zs2zyyjbsaxf1p1nbh"))))
    (build-system copy-build-system)
    (arguments
     (list
      ;; bin/jdtls (Python) starts the server with a read-only shared
      ;; configuration in the store and the workspace data under
      ;; ~/.cache/jdtls; the wrapper pins Java 25, which JDT LS requires.
      #:phases
      #~(modify-phases %standard-phases
          (replace 'unpack
            (lambda* (#:key source #:allow-other-keys)
              (invoke "unzip" "-q" source "extension/server/*")))
          (replace 'install
            (lambda _
              (let ((server (string-append #$output "/share/jdtls"))
                    (bin (string-append #$output "/bin/jdtls")))
                (copy-recursively "extension/server" server)
                (for-each delete-file
                          (find-files server "\\.(bat|cmd)$"))
                (mkdir-p (dirname bin))
                (call-with-output-file bin
                  (lambda (port)
                    (format port "#!~a/bin/sh~%exec ~a/bin/python3 ~a/bin/jdtls \
--java-executable ~a/bin/java \"$@\"~%"
                            #$(this-package-input "bash-minimal")
                            #$(this-package-input "python")
                            server
                            #$(this-package-input "openjdk"))))
                (chmod bin #o555)))))))
    (native-inputs (list unzip))
    (inputs (list bash-minimal openjdk25 python))
    (home-page "https://github.com/eclipse-jdtls/eclipse.jdt.ls")
    (synopsis "Eclipse JDT Language Server (from the redhat.java VSIX)")
    (description "The Eclipse JDT Language Server for Java, as bundled in the
redhat.java extension on Open VSX, started with OpenJDK 25 from Guix.  The
@command{jdtls} command works with Eglot and lsp-mode.")
    (license license:epl2.0)))

;;; sem/packages/apps.scm — npm, Python and JVM applications from lockfiles.
;;;
;;; Lockfiles live in sem/packages/lock/<name>/ (see the README.md there).
;;; The mechanism is (sem build lockfile).

(define-module (sem packages apps)
  #:use-module (guix packages)
  #:use-module (guix build-system trivial)
  #:use-module (guix gexp)
  #:use-module ((guix licenses) #:prefix license:)
  #:use-module (gnu packages base)
  #:use-module (gnu packages gcc)
  #:use-module (gnu packages node)
  #:use-module (gnu packages compression)
  #:use-module ((gnu packages java) #:select (openjdk17))
  #:use-module (sem build lockfile)
  #:use-module (sem packages toolchains))

(define %lock-root
  ;; Absolute path to lock/ next to this module.  (current-filename) can be
  ;; #f when Guix scans modules (-L), hence %load-path.
  (string-append (dirname (search-path %load-path "sem/packages/apps.scm"))
                 "/lock"))

;;; ----------------------------------------------------------------- npm

(define-public claude-agent-acp
  (package
    (name "claude-agent-acp")
    (version "0.101.0")
    (source #f)
    (build-system trivial-build-system)
    (arguments
     (list #:builder
           (npm-app-builder
            (npm-lock-sources (string-append %lock-root
                                             "/claude-agent-acp/package-lock.json"))
            "@agentclientprotocol/claude-agent-acp"
            '(("claude-agent-acp" . "dist/index.js"))
            ;; @anthropic-ai/claude-agent-sdk-linux-x64 ships a native
            ;; glibc claude binary.
            #:patchelf-libs (list glibc (list gcc "lib")))))
    (inputs (list node-lts))
    (home-page "https://github.com/agentclientprotocol/claude-agent-acp")
    (synopsis "ACP adapter for Claude Code (npm, by package-lock.json)")
    (description "ACP adapter for Claude Code, used by agent-shell.  The npm
tree is laid out from package-lock.json, and every tarball is verified
against the integrity value in the lockfile.")
    (license license:asl2.0)))

(define-public prettier
  ;; Emacs (apheleia) formats JSON and YAML with it.
  (package
    (name "prettier")
    (version "3.10.3")
    (source #f)
    (build-system trivial-build-system)
    (arguments
     (list #:builder
           (npm-app-builder
            (npm-lock-sources (string-append %lock-root
                                             "/prettier/package-lock.json"))
            "prettier"
            '(("prettier" . "bin/prettier.cjs")))))
    (inputs (list node-lts))
    (home-page "https://prettier.io")
    (synopsis "Opinionated code formatter (npm, by package-lock.json)")
    (description "Prettier formats JavaScript, JSON, YAML, Markdown and other
languages.  The npm tree is laid out from package-lock.json, and every
tarball is verified against the integrity value in the lockfile.")
    (license license:expat)))

(define-public orgnote-cli
  ;; Emacs Desktop syncs OrgNote with it (desktop-org.el).  The lockfile
  ;; also pulls sqlite3 (a native addon built by an install script) and a
  ;; rollup native binary; the bundled dist/index.js uses neither, so they
  ;; stay unbuilt.
  (package
    (name "orgnote-cli")
    (version "0.65.0")
    (source #f)
    (build-system trivial-build-system)
    (arguments
     (list #:builder
           (npm-app-builder
            (npm-lock-sources (string-append %lock-root
                                             "/orgnote-cli/package-lock.json"))
            "orgnote-cli"
            '(("orgnote-cli" . "dist/index.js")))))
    (inputs (list node-lts))
    (home-page "https://github.com/Artawower/orgnote/tree/master/orgnote-cli")
    (synopsis "OrgNote sync client (npm, by package-lock.json)")
    (description "Command-line client of OrgNote: syncs Org files with the
OrgNote server.  The npm tree is laid out from package-lock.json, and every
tarball is verified against the integrity value in the lockfile.")
    (license license:expat)))

(define-public openspec
  ;; Spec-driven development CLI; the multi-agent openspec flow
  ;; (Emacs Desktop, C-c a m o) works on its openspec/ directory.
  (package
    (name "openspec")
    (version "2.4.2")
    (source #f)
    (build-system trivial-build-system)
    (arguments
     (list #:builder
           (npm-app-builder
            (npm-lock-sources (string-append %lock-root
                                             "/openspec/package-lock.json"))
            "@fission-ai/openspec"
            '(("openspec" . "bin/openspec.js"))
            ;; Quiet by default; a variable set by the caller wins.
            ;; Telemetry: anonymous usage stats sent upstream.  Update
            ;; check: asks the npm registry and offers a self-update that
            ;; would bypass Guix.  Completion tip: the completions below
            ;; are installed, but where openspec does not look.
            #:environment '(("OPENSPEC_TELEMETRY" . "0")
                            ("OPENSPEC_NO_UPDATE_CHECK" . "1")
                            ("OPENSPEC_NO_COMPLETIONS" . "1"))
            ;; Bash completions from the CLI itself (`completion install'
            ;; would write into ~/.local/share).  bash-completion loads
            ;; them from the profile's share/ on XDG_DATA_DIRS.
            #:post-install
            #~(let ((dir (string-append
                          #$output "/share/bash-completion/completions")))
                (mkdir-p dir)
                (setenv "HOME" "/tmp")
                (let* ((port (open-pipe* OPEN_READ
                                         (string-append #$output "/bin/openspec")
                                         "completion" "generate" "bash"))
                       (script (get-bytevector-all port)))
                  (unless (zero? (status:exit-val (close-pipe port)))
                    (error "openspec completion generate failed"))
                  (call-with-output-file (string-append dir "/openspec")
                    (lambda (out) (put-bytevector out script))))))))
    (inputs (list node-lts))
    (home-page "https://github.com/Fission-AI/OpenSpec")
    (synopsis "Spec-driven development for AI coding assistants")
    (description "OpenSpec keeps change proposals, specs and tasks in an
openspec/ directory of the project and drives AI coding assistants through
them.  The npm tree is laid out from package-lock.json, and every tarball is
verified against the integrity value in the lockfile.")
    (license license:expat)))

;;; ----------------------------------------------------------------- jvm

(define-public metals-v2
  ;; Scala (and Java) language server for Emacs (eglot,
  ;; emacs/modules/lang-metals-v2.el).  Metals has no native build: the
  ;; jars coursier resolves, run on JDK 17.  The JVM options are the ones
  ;; Metals v2 needs (JDK compiler internals) plus coursier's launcher
  ;; defaults (-Xss4m -Xms100m).
  (package
    (name "metals-v2")
    (version "2.0.0-RC1")
    (source #f)
    (build-system trivial-build-system)
    (arguments
     (list #:builder
           (jvm-app-builder
            (jar-lock-sources (string-append %lock-root "/metals-v2/jars.tsv"))
            "metals-v2" "scala.meta.metals.Main" openjdk17
            #:jvm-options
            '("-Xss4m" "-Xms100m"
              "-Djol.magicFieldOffset=true"
              "-Djol.tryWithSudo=true"
              "-Djdk.attach.allowAttachSelf"
              "--add-opens=java.base/java.nio=ALL-UNNAMED"
              "--add-opens=java.base/sun.nio.ch=ALL-UNNAMED"
              "--add-exports=jdk.compiler/com.sun.tools.javac.api=ALL-UNNAMED"
              "--add-exports=jdk.compiler/com.sun.tools.javac.code=ALL-UNNAMED"
              "--add-exports=jdk.compiler/com.sun.tools.javac.comp=ALL-UNNAMED"
              "--add-exports=jdk.compiler/com.sun.tools.javac.file=ALL-UNNAMED"
              "--add-exports=jdk.compiler/com.sun.tools.javac.jvm=ALL-UNNAMED"
              "--add-exports=jdk.compiler/com.sun.tools.javac.main=ALL-UNNAMED"
              "--add-exports=jdk.compiler/com.sun.tools.javac.model=ALL-UNNAMED"
              "--add-exports=jdk.compiler/com.sun.tools.javac.parser=ALL-UNNAMED"
              "--add-exports=jdk.compiler/com.sun.tools.javac.processing=ALL-UNNAMED"
              "--add-exports=jdk.compiler/com.sun.tools.javac.resources=ALL-UNNAMED"
              "--add-exports=jdk.compiler/com.sun.tools.javac.tree=ALL-UNNAMED"
              "--add-exports=jdk.compiler/com.sun.tools.javac.util=ALL-UNNAMED"
              "--add-opens=jdk.compiler/com.sun.tools.javac.code=ALL-UNNAMED"
              "--add-opens=jdk.compiler/com.sun.tools.javac.comp=ALL-UNNAMED"
              "--add-opens=jdk.compiler/com.sun.tools.javac.file=ALL-UNNAMED"
              "--add-opens=jdk.compiler/com.sun.tools.javac.parser=ALL-UNNAMED"))))
    (inputs (list `(,openjdk17 "jdk")))
    (home-page "https://scalameta.org/metals/")
    (synopsis "Scala language server, version 2 (jars from Maven Central)")
    (description "Metals v2, the Scala and Java language server.  Its
classpath is the list of jars in jars.tsv, each verified against the
sha256 recorded there.")
    (license license:asl2.0)))

;;; -------------------------------------------------------------- python

(define-public aider
  (package
    (name "aider")
    (version "0.86.2")
    (source #f)
    (build-system trivial-build-system)
    (arguments
     (list #:builder
           (python-app-builder
            (pylock-wheels (string-append %lock-root "/aider/pylock.toml")
                           "312")
            python-standalone-3.12
            (list (list gcc "lib") zlib))))
    (inputs (list python-standalone-3.12))
    (home-page "https://aider.chat")
    (synopsis "AI pair programming in the terminal (by pylock.toml)")
    (description "aider in its own venv on top of python-standalone 3.12.
The wheels come exactly from pylock.toml, each verified against the sha256
in the lockfile.")
    (license license:asl2.0)))

(define (python-lock-app name version lock-dir home-page synopsis description
                         license)
  "A venv (package NAME-venv) from sem/packages/lock/LOCK-DIR/pylock.toml on
python-standalone 3.12."
  (package
    (name (string-append name "-venv"))
    (version version)
    (source #f)
    (build-system trivial-build-system)
    (arguments
     (list #:builder
           (python-app-builder
            (pylock-wheels (string-append %lock-root "/" lock-dir "/pylock.toml")
                           "312")
            python-standalone-3.12
            (list (list gcc "lib") zlib))))
    (inputs (list python-standalone-3.12))
    (home-page home-page)
    (synopsis synopsis)
    (description description)
    (license license)))

(define (commands-only name pkg commands)
  "Package NAME whose bin/ holds only COMMANDS of PKG (symlinks), so the
console scripts of its dependencies stay out of the profile."
  (package
    (inherit pkg)
    (name name)
    (source #f)
    (build-system trivial-build-system)
    (arguments
     (list #:modules '((guix build utils))
           #:builder
           #~(begin
               (use-modules (guix build utils))
               (let ((bin (string-append #$output "/bin")))
                 (mkdir-p bin)
                 (for-each (lambda (c)
                             (symlink (string-append #$pkg "/bin/" c)
                                      (string-append bin "/" c)))
                           '#$commands)))))
    (inputs (list pkg))
    (native-inputs '())
    (propagated-inputs '())))

(define markitdown-venv
  (python-lock-app
   "markitdown" "0.1.10" "markitdown" "https://github.com/microsoft/markitdown"
   "Convert files and office documents to Markdown (by pylock.toml)"
   "markitdown with all optional converters (PDF, DOCX, PPTX, XLSX, audio,
YouTube), in its own venv on top of python-standalone 3.12.  The wheels
come exactly from pylock.toml."
   license:expat))

(define trafilatura-venv
  (python-lock-app
   "trafilatura" "2.4.0" "trafilatura" "https://trafilatura.readthedocs.io"
   "Extract the main text of web pages (by pylock.toml)"
   "trafilatura in its own venv on top of python-standalone 3.12.  The
wheels come exactly from pylock.toml."
   license:asl2.0))

(define-public markitdown (commands-only "markitdown" markitdown-venv '("markitdown")))
(define-public trafilatura (commands-only "trafilatura" trafilatura-venv '("trafilatura")))

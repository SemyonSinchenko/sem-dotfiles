;;; sem/packages/apps.scm — npm, Python and JVM applications from lockfiles.
;;;
;;; Lockfiles live in sem/packages/lock/<name>/ (see the README.md there).
;;; The mechanism is (sem build lockfile).

(define-module (sem packages apps)
  #:use-module (guix packages)
  #:use-module ((srfi srfi-1) #:select (append-map delete-duplicates))
  #:use-module ((gnu packages machine-learning) #:select (ggml llama-cpp))
  #:use-module (guix build-system trivial)
  #:use-module (guix gexp)
  #:use-module (guix git-download)
  #:use-module (guix download)
  #:use-module (guix utils)
  #:use-module (guix build-system pyproject)
  #:use-module ((guix licenses) #:prefix license:)
  #:use-module (gnu packages base)
  #:use-module (gnu packages gcc)
  #:use-module (gnu packages node)
  #:use-module (gnu packages compression)
  #:use-module ((gnu packages check) #:select (python-pytest))
  #:use-module ((gnu packages python-build) #:select (python-hatchling))
  #:use-module ((gnu packages python-web) #:select (python-requests))
  #:use-module ((gnu packages python-xyz)
                #:select (python-diskcache python-jinja2 python-numpy))
  #:use-module ((gnu packages python-build)
                #:select (python-typing-extensions))
  #:use-module ((gnu packages python-science)
                #:select (python-scikit-build-core))
  #:use-module ((gnu packages cmake) #:select (cmake-minimal))
  #:use-module ((gnu packages build-tools) #:select (ninja))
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

(define-public eask
  ;; Emacs package development CLI (Eask files: build, lint, test).  The
  ;; Node part only dispatches: each command runs the `emacs' found on
  ;; PATH with the package's own lisp/ scripts.
  (package
    (name "eask")
    (version "0.12.9")
    (source #f)
    (build-system trivial-build-system)
    (arguments
     (list #:builder
           (npm-app-builder
            (npm-lock-sources (string-append %lock-root
                                             "/eask/package-lock.json"))
            "@emacs-eask/cli"
            '(("eask" . "eask.js")))))
    (inputs (list node-lts))
    (home-page "https://emacs-eask.github.io")
    (synopsis "CLI for building, linting and testing Emacs packages")
    (description "Eask manages Emacs Lisp package development from an Eask
file: dependencies, byte-compilation, linters and test runners.  The npm
tree is laid out from package-lock.json, and every tarball is verified
against the integrity value in the lockfile.")
    (license license:gpl3+)))

(define-public basedpyright
  ;; Python type checker and language server for Emacs (eglot).  The npm
  ;; package runs on node from Guix; the PyPI wheel would bundle its own
  ;; node binary.  The lockfile also lists fsevents (macOS only), which
  ;; npm-lock-sources drops.
  (package
    (name "basedpyright")
    (version "1.40.2")
    (source #f)
    (build-system trivial-build-system)
    (arguments
     (list #:builder
           (npm-app-builder
            (npm-lock-sources (string-append %lock-root
                                             "/basedpyright/package-lock.json"))
            "basedpyright"
            ;; pyright and pyright-langserver: the names other tools
            ;; look for (as the PyPI basedpyright package installs them).
            '(("basedpyright" . "index.js")
              ("basedpyright-langserver" . "langserver.index.js")
              ("pyright" . "index.js")
              ("pyright-langserver" . "langserver.index.js")))))
    (inputs (list node-lts))
    (home-page "https://docs.basedpyright.com")
    (synopsis "Python type checker and language server (fork of pyright)")
    (description "basedpyright is a fork of pyright with extra checks and
Pylance features for language servers other than VS Code.  The npm tree is
laid out from package-lock.json, and every tarball is verified against the
integrity value in the lockfile.")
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

;; Python bindings for llama.cpp, needed by the "bundled" backend of
;; lexicon-cli.  Guix has no recipe for them.  They are built from the PyPI
;; sdist with the llama.cpp it vendors (vendor/llama.cpp): the bindings are
;; ctypes declarations of llama.h structs for that exact llama.cpp
;; revision, and Guix's llama-cpp/ggml are a different, ABI-incompatible
;; revision, so they cannot be loaded in its place.  CPU only.
(define-public python-llama-cpp-python
  (package
    (name "python-llama-cpp-python")
    (version "0.3.38")
    (source
     (origin
       (method url-fetch)
       (uri (pypi-uri "llama_cpp_python" version))
       (sha256
        (base32 "0gz2449xq2dhrgcdzp394gyagswf4f3qd88xcndj6ajyddrwjw05"))))
    (build-system pyproject-build-system)
    (arguments
     (list
      ;; tests/test_llama.py downloads a model from Hugging Face.
      #:test-flags #~(list "--ignore=tests/test_llama.py")
      #:phases
      #~(modify-phases %standard-phases
          (add-before 'build 'set-cmake-args
            (lambda _
              ;; scikit-build-core passes $CMAKE_ARGS to cmake.  Never
              ;; -march=native, so the store item runs on any machine of
              ;; the same baseline; on x86_64 the baseline is x86-64-v3
              ;; (AVX2, FMA, F16C, BMI2), which ggml would drop to plain
              ;; SSE otherwise because SOURCE_DATE_EPOCH turns its
              ;; default instruction sets off.
              (setenv "CMAKE_ARGS"
                      (string-join
                       (append
                        (list "-DGGML_NATIVE=OFF"
                              "-DLLAMA_BUILD_TESTS=OFF"
                              "-DLLAMA_BUILD_EXAMPLES=OFF"
                              "-DLLAMA_BUILD_TOOLS=OFF"
                              "-DLLAMA_BUILD_SERVER=OFF")
                        #$(if (target-x86-64?)
                              #~(list "-DGGML_SSE42=ON" "-DGGML_AVX=ON"
                                      "-DGGML_AVX2=ON" "-DGGML_BMI2=ON"
                                      "-DGGML_FMA=ON" "-DGGML_F16C=ON")
                              #~'()))))
              (setenv "CMAKE_BUILD_PARALLEL_LEVEL"
                      (number->string (parallel-job-count)))))
          (add-after 'install 'remove-stray-cmake-install
            (lambda* (#:key inputs outputs #:allow-other-keys)
              ;; llama.cpp's own install rules also put a second copy of
              ;; its libraries (lib64/) and headers (include/) at the top
              ;; of site-packages.  The bindings load only llama_cpp/lib,
              ;; whose RUNPATH is $ORIGIN.
              (let ((site (site-packages inputs outputs)))
                (for-each (lambda (dir)
                            (delete-file-recursively
                             (string-append site "/" dir)))
                          '("lib64" "include"))))))))
    (native-inputs
     (list cmake-minimal ninja python-scikit-build-core python-pytest))
    (propagated-inputs
     (list python-diskcache python-jinja2 python-numpy
           python-typing-extensions))
    (home-page "https://github.com/abetlen/llama-cpp-python")
    (synopsis "Python bindings for llama.cpp")
    (description "llama-cpp-python provides ctypes bindings for the llama.cpp
library and a high-level @code{Llama} class with an OpenAI-like completion and
chat API.  This build is CPU only and ships its own copy of llama.cpp.")
    (license license:expat)))

(define %lexicon-runtime
  ;; Python packages lexicon-cli imports at run time, with everything they
  ;; propagate: the only entries of its wrapper's GUIX_PYTHONPATH.
  (delete-duplicates
   (append-map (lambda (pkg)
                 (cons pkg (map cadr (package-transitive-propagated-inputs pkg))))
               (list python-requests python-llama-cpp-python))
   eq?))

(define-public lexicon-cli
  ;; CLI half of the Lexicon repository (the Elisp half is
  ;; emacs-lexicon-org in (sem packages emacs), same commit).  An ordinary
  ;; Guix recipe, no lockfile: requests and llama-cpp-python (the optional
  ;; "bundled" backend) come from Guix and this channel.  The bundled
  ;; backend needs a GGUF model in $LEXICON_MODELS_DIR: home/models.sexp
  ;; lists the files of its 1.2b, 2b and 0.8b keys as pinned origins; the
  ;; 2.6b key is downloaded by lexicon-cli itself (with its own sha256
  ;; check) into the same directory.
  (let ((commit "706e6472ceeaa1dfa6771c44ef9bed994669a7a3")
        (revision "1"))
    (package
      (name "lexicon-cli")
      (version (git-version "0.1.0" revision commit))
      (source
       (origin
         (method git-fetch)
         (uri (git-reference
               (url "https://github.com/SemyonSinchenko/lexicon-emacs")
               (commit commit)))
         (file-name (git-file-name name version))
         (sha256
          (base32 "0xadcabjy7aq5zqhpawm4p3gi6sbpijlj0i1bz4gkdb80vagfi25"))))
      (build-system pyproject-build-system)
      (arguments
       (list
        #:phases
        #~(modify-phases %standard-phases
            ;; The wrap phase puts all of GUIX_PYTHONPATH into the bin
            ;; wrapper, native inputs (pytest, hatchling) included.  Wrap
            ;; with the runtime inputs only; restore the path for check.
            (add-before 'wrap 'runtime-python-path
              (lambda* (#:key inputs outputs #:allow-other-keys)
                (let ((build-path (getenv "GUIX_PYTHONPATH"))
                      (sp (string-append "/lib/python"
                                         (python-version
                                          (assoc-ref inputs "python"))
                                         "/site-packages")))
                  (setenv "SEM_BUILD_PYTHONPATH" build-path)
                  (setenv "GUIX_PYTHONPATH"
                          (string-join
                           (filter file-exists?
                                   (map (lambda (dir) (string-append dir sp))
                                        (cons (assoc-ref outputs "out")
                                              (list #$@%lexicon-runtime))))
                           ":")))))
            (add-after 'wrap 'build-python-path
              (lambda _
                (setenv "GUIX_PYTHONPATH" (getenv "SEM_BUILD_PYTHONPATH")))))))
      (native-inputs (list python-hatchling python-pytest))
      ;; Not propagated: the bin wrapper carries the Python path, so
      ;; neither leaks into the profile.
      (inputs (list python-requests python-llama-cpp-python))
      (home-page "https://github.com/SemyonSinchenko/lexicon-emacs")
      (synopsis "Local-first text transforms for Org mode (CLI)")
      (description "lexicon-cli rewrites, summarizes and extracts text read
from stdin with a local model; Emacs (lexicon-org) calls it on a region.")
      (license license:expat))))

;;; ------------------------------------------------------------ llama.cpp

(define-public ggml-cpu-variants
  ;; Guix's ggml is built without -march=native (right for a store item),
  ;; and SOURCE_DATE_EPOCH also turns off ggml's default instruction sets,
  ;; so its one CPU backend runs at the plain x86-64 baseline.  With
  ;; GGML_CPU_ALL_VARIANTS (needs GGML_BACKEND_DL, which Guix already
  ;; sets) ggml builds a CPU backend per x86-64 level and loads the best
  ;; one the machine supports at run time.
  (package/inherit ggml
    (name "ggml-cpu-variants")
    (arguments
     (substitute-keyword-arguments (package-arguments ggml)
       ((#:configure-flags flags)
        #~(cons "-DGGML_CPU_ALL_VARIANTS=ON" #$flags))))))

(define llama-cpp-on-ggml-cpu-variants
  ((package-input-rewriting `((,ggml . ,ggml-cpu-variants))) llama-cpp))

(define-public llama-cpp-cpu-variants
  ;; llama.cpp of the pin (llama-cli, llama-server, ...) on ggml-cpu-variants.
  (package/inherit llama-cpp-on-ggml-cpu-variants
    (name "llama-cpp-cpu-variants")))

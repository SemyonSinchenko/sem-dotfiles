;;; sem/packages/emacs.scm — Emacs packages missing from the main channel.
;;;
;;; Native: emacs-emureader (module built on Guix's MuPDF), emacs-ghostel
;;; (prebuilt libghostty module from GitHub Releases).  Own packages (dbx-el,
;;; org-roam-lbug, lexicon-org) are pinned to a commit; development mode is
;;; `sem-emacs-dev' in home/emacs.scm (working copy ahead in load-path).
;;; Tagged packages are updated with `guix refresh -u' (generic-git
;;; updater); commit-pinned ones by editing the commit/hash.

(define-module (sem packages emacs)
  #:use-module (guix packages)
  #:use-module (guix download)
  #:use-module (guix git-download)
  #:use-module (guix gexp)
  #:use-module (guix build-system emacs)
  #:use-module ((guix licenses) #:prefix license:)
  #:use-module (gnu packages emacs-xyz)
  #:use-module (gnu packages emacs-build)
  #:use-module (gnu packages pdf))

;;; -------------------------------------------------------------- native

(define-public emacs-emureader
  (package
    (name "emacs-emureader")
    (version "0.4.0")
    (source
     (origin
       (method git-fetch)
       (uri (git-reference
             (url "https://codeberg.org/MonadicSheep/emureader")
             (commit version)))
       (file-name (git-file-name name version))
       (sha256
        (base32 "1ml0x27x12nlqlqlarfkn2ldql9g4gjq5fs6dvzln94bwp8izp9s"))))
    (build-system emacs-build-system)
    (arguments
     (list
      #:tests? #f
      #:include #~(cons "^emureader-dyn\\.so$" %default-include)
      #:phases
      #~(modify-phases %standard-phases
          (add-after 'unpack 'build-module
            (lambda _
              ;; USE_PKGCONFIG=no: the Makefile's "Guix/Nix" branch
              ;; (-lmupdf); headers and library come from
              ;; CPATH/LIBRARY_PATH, ld-wrapper writes the RUNPATH to mupdf.
              (invoke "make" "module" "CC=gcc" "USE_PKGCONFIG=no")))
          (add-after 'install 'check-module
            (lambda _
              ;; The module must load into Emacs from the store.
              (let ((dir (elpa-directory #$output)))
                (invoke "emacs" "--batch" "-Q" "-L" dir
                        "--eval" "(progn (require 'emureader) \
(emureader--load-module) \
(unless (featurep 'emureader-dyn) (error \"module not loaded\")) \
(message \"emureader-dyn: ok\"))")))))))
    (inputs (list mupdf))
    (home-page "https://codeberg.org/MonadicSheep/emureader")
    (synopsis "Document reader for Emacs on MuPDF (PDF, EPUB, CBZ, FB2, MOBI)")
    (description "EMuReader (formerly emacs-reader), with its module built
on MuPDF from Guix.  Since 0.4.0 the package is renamed: the library is
@code{emureader}, not @code{reader}.")
    (license license:gpl3+)))

(define-public emacs-ghostel
  (package
    (name "emacs-ghostel")
    (version "0.68.0")
    (source
     (origin
       (method git-fetch)
       (uri (git-reference
             (url "https://github.com/dakra/ghostel")
             (commit (string-append "v" version))))
       (file-name (git-file-name name version))
       (sha256
        (base32 "1sl9sv4w4ffyh3ga1qwi4y49gk4m00i101xmyy2aq8chn6wc2jqy"))))
    (build-system emacs-build-system)
    (arguments
     (list
      #:tests? #f
      #:include #~(cons* "^ghostel-module\\.so$" "^etc/" %default-include)
      #:phases
      #~(modify-phases %standard-phases
          ;; The elisp has strings "/bin/sh\\…" (commands for the shell
          ;; inside the terminal) that patch-el-files cannot resolve.
          (delete 'patch-el-files)
          (add-after 'unpack 'add-prebuilt-module
            (lambda* (#:key inputs #:allow-other-keys)
              ;; The elisp lives in lisp/; ghostel looks for the module
              ;; next to itself (ghostel-module-directory = nil).
              (copy-recursively "etc" "lisp/etc")
              (chdir "lisp")
              (copy-file (assoc-ref inputs "ghostel-module.so")
                         "ghostel-module.so")
              (chmod "ghostel-module.so" #o555)))
          (add-after 'install 'check-module
            (lambda _
              (let ((dir (elpa-directory #$output)))
                (invoke "emacs" "--batch" "-Q" "-L" dir
                        "--eval" "(progn (module-load (expand-file-name \
\"ghostel-module.so\" (car load-path))) \
(message \"ghostel module %s\" (ghostel--module-version)))")))))))
    (native-inputs
     `(("ghostel-module.so"
        ,(origin
           (method url-fetch)
           (uri (string-append "https://github.com/dakra/ghostel/releases/"
                               "download/v" version
                               "/ghostel-module-x86_64-linux.so"))
           (sha256
            (base32 "0dk5v4hz35q1plk4dm70kvfi05hkkf5igawdzzk9slb2hwbha8bh"))))))
    (propagated-inputs (list emacs-compat))
    (supported-systems '("x86_64-linux"))
    (home-page "https://github.com/dakra/ghostel")
    (synopsis "Terminal emulator for Emacs on libghostty")
    (description "Ghostel: elisp from the tag plus the prebuilt native module
from the upstream release (instead of downloading the module on first
run).")
    (license license:gpl3+)))

;;; ------------------------------------------------------- GNU ELPA tar

(define-public emacs-listen
  (package
    (name "emacs-listen")
    (version "0.10.1")
    (source
     (origin
       (method url-fetch)
       (uri (string-append "https://elpa.gnu.org/packages/listen-"
                           version ".tar"))
       (sha256
        (base32 "1ypiv56cj5qiwf3bzipb7ahc3j1adx0fczv0kxfa0j2xc5ndn7z1"))))
    (build-system emacs-build-system)
    (arguments (list #:tests? #f))
    (propagated-inputs
     (list emacs-persist emacs-taxy emacs-taxy-magit-section emacs-transient))
    (home-page "https://github.com/alphapapa/listen.el")
    (synopsis "Audio player for Emacs (mpv/VLC back end)")
    (description "Listen.el from GNU ELPA.")
    (license license:gpl3+)))

;;; ------------------------------------------------ own: lexicon-org

(define-public emacs-lexicon-org
  (let ((commit "706e6472ceeaa1dfa6771c44ef9bed994669a7a3")
        (revision "1"))
    (package
      (name "emacs-lexicon-org")
      (version (git-version "0" revision commit))
      (source
       (origin
         (method git-fetch)
         (uri (git-reference
               (url "https://github.com/SemyonSinchenko/lexicon-emacs")
               (commit commit)))
         (file-name (git-file-name name version))
         (sha256
          (base32 "0xadcabjy7aq5zqhpawm4p3gi6sbpijlj0i1bz4gkdb80vagfi25"))))
      (build-system emacs-build-system)
      (arguments
       (list #:tests? #f
             #:phases
             #~(modify-phases %standard-phases
                 (add-after 'unpack 'chdir (lambda _ (chdir "emacs"))))))
      (home-page "https://github.com/SemyonSinchenko/lexicon-emacs")
      (synopsis "Org front-end for Lexicon")
      (description "The Elisp part of Lexicon (the emacs/ directory of the
repository).")
      ;; LICENSE of the repository: MIT.
      (license license:expat))))

;;; ---------------------------------- snapshots on top of the main channel

(define-public emacs-dashboard-next
  ;; The Desktop config targets the MELPA snapshot:
  ;; dashboard-insert-banner-title and startupify-list with arguments
  ;; appeared after tag 1.8.0 (the one in Guix).
  (let ((commit "a2c49ba27f3a906fd8b059da55104c1ec562b8b6")
        (revision "0"))
    (package
      (inherit emacs-dashboard)
      (name "emacs-dashboard-next")
      (version (git-version "1.8.0" revision commit))
      (source
       (origin
         (method git-fetch)
         (uri (git-reference
               (url "https://github.com/emacs-dashboard/emacs-dashboard")
               (commit commit)))
         (file-name (git-file-name name version))
         (sha256
          (base32 "0z2gm1m99f1rkddina937zwngd396xxj9pylr1vy4shj53vl0804")))))))

;; agent-shell moves fast, and its Guix package lags behind; these three
;; follow upstream releases.  To move to the latest release:
;;   guix refresh -L . -u emacs-agent-shell-latest emacs-acp-latest \
;;     emacs-shell-maker-latest
;; then check the Package-Requires line of agent-shell.el against the
;; acp and shell-maker versions here.
(define-public emacs-acp-latest
  (package
    (inherit emacs-acp)
    (name "emacs-acp-latest")
    (version "0.21.1")
    (source
     (origin
       (method git-fetch)
       (uri (git-reference
             (url "https://github.com/xenodium/acp.el")
             (commit (string-append "v" version))))
       (file-name (git-file-name name version))
       (sha256
        (base32 "1nbl960ax20ys5z036qac0xin2h72902r36jlkz64bjsahx4vv72"))))
    (arguments
     ;; acp-test-shutdown-stops-agent-process-group fails in the build
     ;; container (its child outlives the process group).
     (list #:tests? #f))
    (properties '((upstream-name . "acp")))))

(define-public emacs-shell-maker-latest
  (package
    (inherit emacs-shell-maker)
    (name "emacs-shell-maker-latest")
    (version "0.98.5")
    (source
     (origin
       (method git-fetch)
       (uri (git-reference
             (url "https://github.com/xenodium/shell-maker")
             (commit (string-append "v" version))))
       (file-name (git-file-name name version))
       (sha256
        (base32 "13gxqk9x32gv1qyh9wsxl02h10yag5zhp0if0n4qz7nl0xp5a0rr"))))
    (properties '((upstream-name . "shell-maker")))))

(define-public emacs-agent-shell-latest
  (package
    (inherit emacs-agent-shell)
    (name "emacs-agent-shell-latest")
    (version "1.1.8")
    (source
     (origin
       (method git-fetch)
       (uri (git-reference
             (url "https://github.com/xenodium/agent-shell")
             (commit (string-append "v" version))))
       (file-name (git-file-name name version))
       (sha256
        (base32 "1rynvd9nrh5z2i23fxc7njdl2w7bg2bq60nzjwdc903hff624zdi"))))
    (arguments
     ;; The Guix recipe deletes known-failing upstream tests by name;
     ;; those names change between releases, so the suite is skipped.
     (list #:tests? #f))
    (propagated-inputs
     (modify-inputs (package-propagated-inputs emacs-agent-shell)
       (replace "emacs-acp" emacs-acp-latest)
       (replace "emacs-shell-maker" emacs-shell-maker-latest)))
    (properties '((upstream-name . "agent-shell")))))

;;; ------------------------------------------ MELPA and own, from git

(define-public emacs-bluesky
  (package
      (name "emacs-bluesky")
      (version "0.1.4")
      (source
       (origin
         (method git-fetch)
         (uri (git-reference
               (url "https://github.com/ahyatt/emacs-bluesky")
               (commit version)))
         (file-name (git-file-name name version))
         (sha256 (base32 "1pnpv3g24w54c2za7h1pbv5mkv2s65n7g2qlhr66i1zbhkgf1l2d"))))
      (build-system emacs-build-system)
      (propagated-inputs (list emacs-plz emacs-futur emacs-vui))
      (home-page "https://github.com/ahyatt/emacs-bluesky")
      (synopsis "Bluesky client")
      (description "Bluesky client.
Packaged in the sem channel; not in the main Guix channel.")
      (license license:gpl3+)))

(define-public emacs-browser-gt
  (package
      (name "emacs-browser-gt")
      (version "0.95")
      (source
       (origin
         (method git-fetch)
         (uri (git-reference
               (url "https://github.com/dmgerman/browser-gt")
               (commit (string-append "v" version))))
         (file-name (git-file-name name version))
         (sha256 (base32 "1m7xzxc6nxdhpl2snjd7kwh8fv0wfwbmjjfb78y87nzrdksfdhm3"))))
      (build-system emacs-build-system)
      (arguments (list #:tests? #f))
      (propagated-inputs (list emacs-websocket))   ;org is built in (9.8.7)
      (home-page "https://github.com/dmgerman/browser-gt")
      (synopsis "Control a browser from Emacs")
      (description "Control a browser from Emacs.
Packaged in the sem channel; not in the main Guix channel.")
      (license license:gpl3+)))

(define-public emacs-dired-gitignore
  (package
      (name "emacs-dired-gitignore")
      (version "0.2.0")
      (source
       (origin
         (method git-fetch)
         (uri (git-reference
               (url "https://github.com/johannes-mueller/dired-gitignore.el")
               (commit version)))
         (file-name (git-file-name name version))
         (sha256 (base32 "0lf2c3r4p7a92jx967346pkg666qmja1y0h0jvf9aibxj6lgngjj"))))
      (build-system emacs-build-system)
      (home-page "https://github.com/johannes-mueller/dired-gitignore.el")
      (synopsis "Hide gitignored files in Dired")
      (description "Hide gitignored files in Dired.
Packaged in the sem channel; not in the main Guix channel.")
      (license license:gpl3+)))

(define-public emacs-eca
  (package
      (name "emacs-eca")
      (version "0.12.0")
      (source
       (origin
         (method git-fetch)
         (uri (git-reference
               (url "https://github.com/editor-code-assistant/eca-emacs")
               (commit version)))
         (file-name (git-file-name name version))
         (sha256 (base32 "06fsz3ys9dlfrxrpzyn2f0p1ay5v2clcia4hmln2s7dnhi1cqk3a"))))
      (build-system emacs-build-system)
      (propagated-inputs
       (list emacs-dash emacs-s emacs-f
             emacs-markdown-mode emacs-compat))
      (home-page "https://github.com/editor-code-assistant/eca-emacs")
      (synopsis "Editor Code Assistant client")
      (description "Editor Code Assistant client.
Packaged in the sem channel; not in the main Guix channel.")
      (license license:asl2.0)))

(define-public emacs-markdown-modern
  (package
      (name "emacs-markdown-modern")
      (version "2.2.0")
      (source
       (origin
         (method git-fetch)
         (uri (git-reference
               (url "https://github.com/rjprins/markdown-modern")
               (commit version)))
         (file-name (git-file-name name version))
         (sha256 (base32 "0xbvk1v06p19nrb8ffmsgswr88al5wb29cq1xxsv9lr50q4mrxsf"))))
      (build-system emacs-build-system)
      (arguments
       (list #:tests? #f                ; upstream tests fetch packages
             #:phases #~(modify-phases %standard-phases
                          (add-after 'unpack 'chdir
                            (lambda _ (chdir "lisp"))))))
      (home-page "https://github.com/rjprins/markdown-modern")
      (synopsis "Modern styling for Markdown buffers")
      (description "Modern styling for Markdown buffers.
Packaged in the sem channel; not in the main Guix channel.")
      (license license:gpl3+)))

(define-public emacs-pomm
  (package
      (name "emacs-pomm")
      (version "0.2.0")
      (source
       (origin
         (method git-fetch)
         (uri (git-reference
               (url "https://github.com/SqrtMinusOne/pomm.el")
               (commit version)))
         (file-name (git-file-name name version))
         (sha256 (base32 "1d302d5ffin1ckgbbj041rd9dwadh88n03ax0ja4gg03g2r3y5ci"))))
      (build-system emacs-build-system)
      (arguments (list #:include #~(cons "^resources/" %default-include)))
      (propagated-inputs (list emacs-alert emacs-transient))
      (home-page "https://github.com/SqrtMinusOne/pomm.el")
      (synopsis "Pomodoro and third-time timers")
      (description "Pomodoro and third-time timers.
Packaged in the sem channel; not in the main Guix channel.")
      (license license:gpl3+)))

(define-public emacs-python-mode
  (package
      (name "emacs-python-mode")
      (version "6.3.1")
      (source
       (origin
         (method git-fetch)
         (uri (git-reference
               (url "https://gitlab.com/python-mode-devs/python-mode")
               (commit version)))
         (file-name (git-file-name name version))
         (sha256 (base32 "0xrx88asia9yar5j6sqzvp6svzqcbpzg95hskcm4yhd16wy0mh3j"))))
      (build-system emacs-build-system)
      (arguments
       (list #:include #~(list "^python-mode\\.el$")
             #:tests? #f
             ;; template strings like "bin/…" in python-mode.el
             #:phases #~(modify-phases %standard-phases
                          (delete 'patch-el-files))))
      (home-page "https://gitlab.com/python-mode-devs/python-mode")
      (synopsis "Python major mode (python-mode.el)")
      (description "Python major mode (python-mode.el).
Packaged in the sem channel; not in the main Guix channel.")
      (license license:gpl3+)))

(define-public emacs-rainbow-csv
(let ((commit "5763375e48e870ffd284e051eb2428cac743d7e0")
        (revision "0"))
    (package
      (name "emacs-rainbow-csv")
      (version (git-version "0" revision commit))
      (source
       (origin
         (method git-fetch)
         (uri (git-reference
               (url "https://github.com/emacs-vs/rainbow-csv")
               (commit commit)))
         (file-name (git-file-name name version))
         (sha256 (base32 "0vyw7cs7f3c3kjb4z5w2mf7qyf2nb50ds5ywa667ag77qkglih9m"))))
      (build-system emacs-build-system)
      (arguments (list #:tests? #f))
      (propagated-inputs (list emacs-csv-mode))
      (home-page "https://github.com/emacs-vs/rainbow-csv")
      (synopsis "Highlight CSV columns")
      (description "Highlight CSV columns.
Packaged in the sem channel; not in the main Guix channel.")
      (license license:gpl3+))))

(define-public emacs-reddigg
(let ((commit "54f8bc5bfef9145937c2c6ad1cd7fcc99dc37d6a")
        (revision "0"))
    (package
      (name "emacs-reddigg")
      (version (git-version "0" revision commit))
      (source
       (origin
         (method git-fetch)
         (uri (git-reference
               (url "https://github.com/thanhvg/emacs-reddigg")
               (commit commit)))
         (file-name (git-file-name name version))
         (sha256 (base32 "1ab70r9z43ni6fmn5m8cb75vqlg946g5s1ld4qxfplxd3vvz8fhd"))))
      (build-system emacs-build-system)
      (propagated-inputs (list emacs-promise emacs-ht))   ;org is built in
      (home-page "https://github.com/thanhvg/emacs-reddigg")
      (synopsis "Read Reddit in Org buffers")
      (description "Read Reddit in Org buffers.
Packaged in the sem channel; not in the main Guix channel.")
      (license license:gpl3+))))

(define-public emacs-visual-regexp-steroids
  (package
      (name "emacs-visual-regexp-steroids")
      (version "1.1.0")
      (source
       (origin
         (method git-fetch)
         (uri (git-reference
               (url "https://github.com/benma/visual-regexp-steroids.el")
               (commit (string-append "v" version))))
         (file-name (git-file-name name version))
         (sha256 (base32 "1isqa4ck6pm4ykcrkr0g1qj8664jkpcsrq0f8dlb0sksns2dqkwj"))))
      (build-system emacs-build-system)
      (arguments (list #:include #~(cons "^regexp\\.py$" %default-include)))
      (propagated-inputs (list emacs-visual-regexp))
      (home-page "https://github.com/benma/visual-regexp-steroids.el")
      (synopsis "Python regexps for visual-regexp")
      (description "Python regexps for visual-regexp.
Packaged in the sem channel; not in the main Guix channel.")
      (license license:gpl3+)))

(define-public emacs-yasnippet-capf
(let ((commit "f53c42a996b86fc95b96bdc2deeb58581f48c666")
        (revision "0"))
    (package
      (name "emacs-yasnippet-capf")
      (version (git-version "0" revision commit))
      (source
       (origin
         (method git-fetch)
         (uri (git-reference
               (url "https://github.com/elken/yasnippet-capf")
               (commit commit)))
         (file-name (git-file-name name version))
         (sha256 (base32 "1hwsra5w150dfswkvw3jryhkg538nm3ig74xzfplzbg0n6v7qs19"))))
      (build-system emacs-build-system)
      (propagated-inputs (list emacs-yasnippet))
      (home-page "https://github.com/elken/yasnippet-capf")
      (synopsis "Completion-at-point for yasnippet")
      (description "Completion-at-point for yasnippet.
Packaged in the sem channel; not in the main Guix channel.")
      (license license:gpl3+))))

(define-public emacs-dsh-emacs
  (package
      (name "emacs-dsh-emacs")
      (version "0.8.0")
      (source
       (origin
         (method git-fetch)
         (uri (git-reference
               (url "https://github.com/vritser/dsh-emacs")
               (commit (string-append "v" version))))
         (file-name (git-file-name name version))
         (sha256 (base32 "1gzy5xxm0p0gxl68d0cskn1w09l5w54567mfpcpirx38l596isrj"))))
      (build-system emacs-build-system)
      (arguments (list #:tests? #f))
      (home-page "https://github.com/vritser/dsh-emacs")
      (synopsis "Emacs front-end for the dsh agent")
      (description "Emacs front-end for the dsh agent.
Packaged in the sem channel; not in the main Guix channel.")
      (license license:gpl3+)))

(define-public emacs-dbx
(let ((commit "d4c4ea56304cd56a304126aae4c5a8fe3a4be20b")
        (revision "0"))
    (package
      (name "emacs-dbx")
      (version (git-version "0" revision commit))
      (source
       (origin
         (method git-fetch)
         (uri (git-reference
               (url "https://github.com/SemyonSinchenko/dbx-el")
               (commit commit)))
         (file-name (git-file-name name version))
         (sha256 (base32 "1gdncwsdxgv3rvnq22ig85fp66vbr3kl3gdllprvqz1x9sx0hynd"))))
      (build-system emacs-build-system)
      (arguments (list #:tests? #f))
      (propagated-inputs (list emacs-transient))
      (home-page "https://github.com/SemyonSinchenko/dbx-el")
      (synopsis "Databricks and Spark Connect from Emacs")
      (description "Databricks and Spark Connect from Emacs.
Packaged in the sem channel; not in the main Guix channel.")
      (license license:gpl3+))))

(define-public emacs-org-roam-lbug
(let ((commit "5c03f883265001cd7242f25147f6ad476b5a2150")
        (revision "0"))
    (package
      (name "emacs-org-roam-lbug")
      (version (git-version "0" revision commit))
      (source
       (origin
         (method git-fetch)
         (uri (git-reference
               (url "https://github.com/SemyonSinchenko/org-roam-ladybug")
               (commit commit)))
         (file-name (git-file-name name version))
         (sha256 (base32 "01d2fk8l9dzmcz1p78xk3w9mfsc7gwxs2d6p43nlrg9b04v2wzh7"))))
      (build-system emacs-build-system)
      (arguments (list #:tests? #f))
      (propagated-inputs (list emacs-org-roam emacs-gptel))
      (home-page "https://github.com/SemyonSinchenko/org-roam-ladybug")
      (synopsis "Org-roam graph in LadybugDB")
      (description "Org-roam graph in LadybugDB.
Packaged in the sem channel; not in the main Guix channel.")
      (license license:gpl3+))))

;;; ------------------------------------------------ Guix integration

(define-public emacs-sem-guix-package
  (package
    (name "emacs-sem-guix-package")
    (version "0.1")
    (source (local-file (string-append
                         (dirname (search-path %load-path
                                               "sem/packages/emacs.scm"))
                         "/aux-files/emacs/sem-guix-package.el")))
    (build-system emacs-build-system)
    (arguments (list #:tests? #f))
    (home-page #f)
    (synopsis "Make package.el a no-op when packages come from a Guix profile")
    (description "Loaded from early-init.el when @env{SEM_EMACS_PROFILE} is
set: package-install and use-package :ensure/:vc only check that the package
is on load-path and keep a list of missing ones.")
    (license license:gpl3+)))

(define-public emacs-sem-secrets
  (package
    (name "emacs-sem-secrets")
    (version "0.3.1")
    (source (local-file (string-append
                         (dirname (search-path %load-path
                                               "sem/packages/emacs.scm"))
                         "/aux-files/emacs/sem-secrets.el")))
    (build-system emacs-build-system)
    ;; ERT: tests/sem-secrets/run.sh (needs the stubs and ssh-keygen).
    (arguments (list #:tests? #f))
    (home-page #f)
    (synopsis "Secret registry rotation workflow for Emacs")
    (description "Secret registry (secrets/registry.sexp, @code{read} only):
rotation.org with rotation and expiry dates, DONE updates the registry,
registration and update of values over the Secret Service (KeePassXC) or
keepassxc-cli, a dashboard of due and expiry dates, key rotation via
ssh-keygen and gh, and a prefix keymap for the commands.")
    (license license:gpl3+)))

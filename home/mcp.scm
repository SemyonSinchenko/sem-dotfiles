;;; home/mcp.scm — MCP servers on the host for the agents.
;;;
;;; github-ro-mcp: read-only GitHub for the agents of the launch menu
;;; (C-c a d r, section MCP).  github-mcp-server runs here with the
;;; token of the registry entry GITHUB_RO_MCP_TOKEN (consumer
;;; github-ro-mcp); agents/github-ro-mcp puts it behind a loopback URL, a
;;; bearer key and an owner allowlist.  Agents in podman reach the port
;;; through pasta (sem-agent-run --forward-port), the guix and host
;;; isolations share the host's network.
;;;
;;; The unit is not started at login: the token is read from KeePassXC at
;;; start, so the Emacs launch menu starts it (`systemctl --user start')
;;; when a launch asks for it, while the database is unlocked.

(define-module (home mcp)
  #:use-module (gnu home services)
  #:use-module ((gnu packages bash) #:select (bash-minimal))
  #:use-module ((gnu packages python) #:select (python))
  #:use-module (guix packages)
  #:use-module (guix gexp)
  #:use-module (guix build-system trivial)
  #:use-module ((sem packages binaries) #:select (github-mcp-server-bin))
  #:use-module (sem services systemd)
  #:use-module (home ports)
  #:use-module ((home secrets) #:select (secret-wrapped? %wrapper-dir))
  #:export (%mcp-services
            %github-ro-mcp-owners
            %github-ro-mcp-toolsets))

(define %repo
  (canonicalize-path (dirname (dirname (search-path %load-path "home/mcp.scm")))))

;; GitHub owners the agents may read (users or organizations).
(define %github-ro-mcp-owners
  '("semyonsinchenko" "apache" "querygraph"))

;; github-mcp-server toolsets.  `context' is get_me and teams.
(define %github-ro-mcp-toolsets
  '("context" "issues" "pull_requests" "repos" "actions" "discussions"))

(define github-ro-mcp
  (package
    (name "github-ro-mcp")
    (version "0")
    (source #f)
    (build-system trivial-build-system)
    (arguments
     (list
      #:modules '((guix build utils))
      #:builder
      #~(begin
          (use-modules (guix build utils))
          (let ((bin (string-append #$output "/bin"))
                (lib (string-append #$output "/libexec")))
            (mkdir-p bin)
            (mkdir-p lib)
            (copy-file #$(local-file (string-append %repo "/agents/github-ro-mcp")
                                     "github-ro-mcp")
                       (string-append lib "/github-ro-mcp"))
            (call-with-output-file (string-append bin "/github-ro-mcp")
              (lambda (port)
                (format port "#!~a~%exec ~a/bin/python3 -I ~a/github-ro-mcp \"$@\"~%"
                        #$(file-append bash-minimal "/bin/sh")
                        #$python lib)))
            (chmod (string-append bin "/github-ro-mcp") #o555)))))
    (home-page #f)
    (synopsis "Read-only GitHub MCP endpoint for the agents")
    (description "A loopback streamable-HTTP front of github-mcp-server
that keeps the token on the host and limits tool calls to a list of owners.")
    (license #f)))

(define %port (host-port 'github-ro-mcp))

(define github-ro-mcp-unit
  (systemd-unit
    (name "github-ro-mcp.service")
    (enable? #f)
    (sections
     `(("Unit"
        ("Description" . "Read-only GitHub MCP for the agents (127.0.0.1 only)"))
       ("Service"
        ("Type" . "notify")
        ;; The secret wrapper (home/secrets.scm) exports GITHUB_RO_MCP_TOKEN
        ;; and runs the real github-ro-mcp from PATH; without a registry
        ;; entry for the consumer the bridge starts bare and refuses.
        ("ExecStart"
         . ,(string-append
             (if (secret-wrapped? 'github-ro-mcp)
                 (string-append "%h/" %wrapper-dir)
                 "%h/.guix-home/profile/bin")
             "/github-ro-mcp"
             " --listen 127.0.0.1:" (number->string %port)
             " --owners " (string-join %github-ro-mcp-owners ",")
             " --runtime-dir %t/github-ro-mcp"
             " -- %h/.guix-home/profile/bin/github-mcp-server stdio"
             ;; --read-only is the only write guard; the bridge refuses to
             ;; start without it.  No --lockdown-mode: it asks GitHub for
             ;; the permission of each author, which needs push access, so
             ;; issues and PRs of repositories we cannot push to fail.
             " --read-only"
             " --toolsets=" (string-join %github-ro-mcp-toolsets ",")))
        ("Environment" . "PATH=%h/.guix-home/profile/bin:/usr/bin:/bin")
        ("RuntimeDirectory" . "github-ro-mcp")
        ("RuntimeDirectoryMode" . "0700")
        ;; Room for the KeePassXC access dialog of the wrapper.
        ("TimeoutStartSec" . "120")
        ("Restart" . "on-failure")
        ("RestartSec" . "10")
        ;; A refused token (exit 1) must not ask KeePassXC again and again.
        ("RestartPreventExitStatus" . "1")
        ;; No ProtectHome/PrivateTmp: in a user manager they imply a user
        ;; namespace, and the wrapper must reach the session bus as us.
        ("NoNewPrivileges" . "yes"))))))

(define %mcp-services
  (list
   (simple-service 'github-ro-mcp home-profile-service-type
                   (list github-ro-mcp github-mcp-server-bin))
   (simple-service 'github-ro-mcp-unit home-systemd-service-type
                   (list github-ro-mcp-unit))))

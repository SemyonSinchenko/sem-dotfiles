;;; desktop-agent-launch-tests.el --- ERT tests of the agent launch menu -*- lexical-binding: t; -*-

;;; Commentary:
;; The registry is a fixed list of forms; no KeePassXC, no agents.
;;
;;   emacs --batch -L modules -l ert -l tests/desktop-agent-launch-tests.el \
;;         -f ert-run-tests-batch-and-exit

;;; Code:

(require 'ert)
(require 'cl-lib)

(eval-and-compile
  (add-to-list 'load-path
               (expand-file-name "../modules"
                                 (file-name-directory
                                  (or load-file-name buffer-file-name
                                      default-directory)))))

(require 'desktop-agent-launch)

(defconst desktop-agent-launch-tests--registry
  '((secret DEEPSEEK_API_KEY :kind env :vault "AI/deepseek/DEEPSEEK_API_KEY"
            :consumers (emacs-desktop run-claude run-dsh agent:dsh@work)
            :status live)
    (secret ZAI_API_KEY :kind env :vault "AI/z-ai/ZAI_API_KEY"
            :consumers (run-claude run-dsh agent:dsh@work) :status live)
    (secret OPENROUTER_API_KEY :kind env :vault "AI/openrouter/KEY"
            :consumers (emacs-desktop) :status live)
    (secret OPENROUTER_KEY :kind env :alias-of OPENROUTER_API_KEY
            :consumers (project:x) :status alias)
    (secret BENCH_AWS :kind env :vault "Infra/AWS/bench"
            :consumers (agent:claude@personal) :status live)
    (secret OLD_KEY :kind env :vault "Old/key" :consumers (run-claude)
            :status revoke)
    (secret aws-fs-benchmark :kind ssh-auth :vault "Infra/AWS/fs-benchmark"
            :consumers (ssh:ec2) :status live)
    (secret github-auth :kind ssh-auth :vault "Dev/GitHub/auth"
            :consumers (git:github) :status eval))
  "A registry for the tests.")

(defmacro desktop-agent-launch-tests--with-registry (&rest body)
  "Run BODY with the test registry."
  `(let ((my-agent-launch--registry-function
          (lambda () desktop-agent-launch-tests--registry))
         (my-desktop-agent-launch-accounts
          '("claude@work" "claude@personal" "dsh@work"))
         (my-desktop-agent-launch-default-isolation 'podman)
         (my-desktop-agent-launch-mcp-servers
          '((github-ro :url "http://127.0.0.1:7332/mcp" :port 7332
                       :service "github-ro-mcp.service"
                       :bearer-file "github-ro-mcp/bearer" :default t)
            (other :url "http://127.0.0.1:7400/mcp")))
         (my-agent-launch--state nil))
     ,@body))

(ert-deftest desktop-agent-launch-own-secrets ()
  "An account owns the agent:ACCOUNT env secrets only, not run-TOOL's."
  (desktop-agent-launch-tests--with-registry
   (should (equal (mapcar #'cadr (my-agent-launch--own-secrets
                                  "claude@personal"
                                  desktop-agent-launch-tests--registry))
                  '(BENCH_AWS)))
   (should-not (my-agent-launch--own-secrets
                "claude@work" desktop-agent-launch-tests--registry))
   (should (equal (mapcar #'cadr (my-agent-launch--own-secrets
                                  "dsh@work"
                                  desktop-agent-launch-tests--registry))
                  '(DEEPSEEK_API_KEY ZAI_API_KEY)))))

(ert-deftest desktop-agent-launch-alias-vault ()
  "An alias takes the vault path of its target."
  (let ((forms desktop-agent-launch-tests--registry))
    (should (equal (my-agent-launch--vault
                    (my-agent-launch--form 'OPENROUTER_KEY forms) forms)
                   "AI/openrouter/KEY"))))

(ert-deftest desktop-agent-launch-candidates ()
  "Only live/alias env secrets and live ssh-auth keys are offered."
  (let ((forms desktop-agent-launch-tests--registry))
    (should-not (memq 'OLD_KEY (mapcar #'cadr (my-agent-launch--env-candidates
                                               forms))))
    (should (memq 'OPENROUTER_KEY
                  (mapcar #'cadr (my-agent-launch--env-candidates forms))))
    (should (equal (mapcar #'cadr (my-agent-launch--ssh-candidates forms))
                   '(aws-fs-benchmark)))))

(ert-deftest desktop-agent-launch-switch-agent-resets ()
  "Switching agents resets the secrets to the new agent's own."
  (desktop-agent-launch-tests--with-registry
   (setq my-agent-launch--state
         (my-agent-launch--default-state "/p/" "claude@personal"))
   (my-agent-launch--update
    :secrets (lambda (old) (append old (list (cons 'OPENROUTER_KEY "OR")))))
   (my-agent-launch--set-agent "dsh@work")
   (should (equal (plist-get my-agent-launch--state :secrets)
                  '((DEEPSEEK_API_KEY . "DEEPSEEK_API_KEY")
                    (ZAI_API_KEY . "ZAI_API_KEY"))))
   (my-agent-launch--set-agent "claude@work")
   (should-not (plist-get my-agent-launch--state :secrets))))

(ert-deftest desktop-agent-launch-preset-roundtrip ()
  "A state survives the preset round trip and the preset is safe."
  (desktop-agent-launch-tests--with-registry
   (let* ((state (list :root "/p/" :agent "claude@personal" :isolation 'guix
                       :with-guix t
                       :secrets '((BENCH_AWS . "AWS_ACCESS_KEY_ID"))
                       :ssh '(aws-fs-benchmark)
                       :mounts '(("~/data" . ro))
                       :mcp '(other)
                       :preset nil))
          (preset (my-agent-launch--state-to-preset "bench" state)))
     (should (my-agent-launch-presets-safe-p (list preset)))
     (should (equal (my-agent-launch--state-from-preset "/p/" preset)
                    (plist-put (copy-sequence state) :preset "bench"))))))

(ert-deftest desktop-agent-launch-preset-unsafe ()
  "Code or unknown keys in a preset make it unsafe."
  (should-not (my-agent-launch-presets-safe-p
               '(("x" :agent (shell-command "rm -rf ~")))))
  (should-not (my-agent-launch-presets-safe-p '(("x" :eval t))))
  (should-not (my-agent-launch-presets-safe-p '(("x" :isolation docker))))
  (should-not (my-agent-launch-presets-safe-p '(("x" :mounts (("/" . all))))))
  (should (my-agent-launch-presets-safe-p nil)))

(ert-deftest desktop-agent-launch-argv ()
  "The launcher gets variable names and KeePassXC paths, nothing else."
  (desktop-agent-launch-tests--with-registry
   (let ((my-desktop-agent-launch-command "sem-agent-run"))
     (should (equal (my-agent-launch--argv
                     (list :root "/p/" :agent "claude@personal"
                           :isolation 'podman
                           :secrets '((BENCH_AWS . "AWS_ACCESS_KEY_ID")
                                      (OPENROUTER_KEY . "OR"))
                           :ssh '(aws-fs-benchmark)
                           :mounts '(("/data" . ro))))
                    '("sem-agent-run" "--account" "claude@personal"
                      "--isolation" "podman" "--root" "/p"
                      "--secret" "AWS_ACCESS_KEY_ID=Infra/AWS/bench"
                      "--secret" "OR=AI/openrouter/KEY"
                      "--ssh" "Infra/AWS/fs-benchmark"
                      "--mount" "/data:ro"))))))

(ert-deftest desktop-agent-launch-with-guix ()
  "The host's guix is passed only with guix isolation, and survives a preset."
  (desktop-agent-launch-tests--with-registry
   (let ((my-desktop-agent-launch-command "sem-agent-run")
         (state (list :root "/p/" :agent "claude@work" :isolation 'guix
                      :with-guix t)))
     (should (member "--with-guix" (my-agent-launch--argv state)))
     (should-not (member "--with-guix"
                         (my-agent-launch--argv
                          (plist-put (copy-sequence state) :isolation 'podman))))
     (let ((preset (my-agent-launch--state-to-preset "x" state)))
       (should (my-agent-launch-presets-safe-p (list preset)))
       (should (plist-get (my-agent-launch--state-from-preset "/p/" preset)
                          :with-guix)))
     (should-not (my-agent-launch-presets-safe-p '(("x" :with-guix "yes")))))))

(ert-deftest desktop-agent-launch-argv-refuses-unknown ()
  "A secret must be in the registry, with the right kind."
  (desktop-agent-launch-tests--with-registry
   (should-error (my-agent-launch--argv
                  (list :root "/p/" :agent "claude@work" :isolation 'podman
                        :secrets '((NOPE . "NOPE"))))
                 :type 'user-error)
   (should-error (my-agent-launch--argv
                  (list :root "/p/" :agent "claude@work" :isolation 'podman
                        :ssh '(ZAI_API_KEY)))
                 :type 'user-error)))

(ert-deftest desktop-agent-launch-run ()
  "A launch starts the tool's harness with the launcher command and
keeps its state in the shell."
  (desktop-agent-launch-tests--with-registry
   (let ((buffer (generate-new-buffer " shell"))
         started hooked)
     (unwind-protect
         (cl-letf (((symbol-function 'my-dsh-acp--start)
                    (lambda (root harness session-id command name
                                  &optional mcp)
                      (push (list root harness session-id (car command) name
                                  mcp)
                            started)
                      buffer)))
           (let ((my-agent-launch-started-functions
                  (list (lambda (b s) (push (cons b (plist-get s :agent))
                                            hooked)))))
             (my-agent-launch-run (list :root "/p/" :agent "dsh@work"
                                        :isolation 'none)
                                  "s-1"))
           (should (equal started
                          '(("/p/" dsh "s-1" "sem-agent-run" "DSH dsh@work"
                             nil))))
           (should (equal hooked (list (cons buffer "dsh@work"))))
           (should (equal (plist-get (buffer-local-value 'my-agent-launch-spec
                                                         buffer)
                                     :agent)
                          "dsh@work")))
       (kill-buffer buffer)))))

;; ------------------------------------------------------------------ MCP

(ert-deftest desktop-agent-launch-mcp-defaults ()
  "A new launch has the default MCP servers; an old preset gets them too."
  (desktop-agent-launch-tests--with-registry
   (should (equal (plist-get (my-agent-launch--default-state
                              "/p/" "claude@work")
                             :mcp)
                  '(github-ro)))
   (should (equal (plist-get (my-agent-launch--state-from-preset
                              "/p/" '("old" :agent "claude@work"))
                             :mcp)
                  '(github-ro)))
   (should (equal (plist-get (my-agent-launch--state-from-preset
                              "/p/" '("off" :agent "claude@work" :mcp nil))
                             :mcp)
                  nil))
   (should (my-agent-launch-presets-safe-p '(("x" :mcp (github-ro)))))
   (should-not (my-agent-launch-presets-safe-p '(("x" :mcp ("github-ro")))))))

(ert-deftest desktop-agent-launch-mcp-forward-port ()
  "Only podman launches forward the MCP ports."
  (desktop-agent-launch-tests--with-registry
   (let ((my-desktop-agent-launch-command "sem-agent-run")
         (state (list :root "/p/" :agent "claude@work" :isolation 'podman
                      :mcp '(github-ro other))))
     (should (equal (last (my-agent-launch--argv state) 2)
                    '("--forward-port" "7332")))
     (should-not (member "--forward-port"
                         (my-agent-launch--argv
                          (plist-put (copy-sequence state)
                                     :isolation 'guix))))
     (should-error (my-agent-launch--argv
                    (plist-put (copy-sequence state) :mcp '(nope)))
                   :type 'user-error))))

(ert-deftest desktop-agent-launch-mcp-servers ()
  "The launch starts the unit and hands URL and bearer key to agent-shell."
  (desktop-agent-launch-tests--with-registry
   (let* ((dir (make-temp-file "mcp-run" t))
          (started nil)
          (my-agent-launch--start-service-function
           (lambda (unit) (push unit started))))
     (unwind-protect
         (cl-letf (((symbol-function 'my-agent-launch--runtime-dir)
                    (lambda () dir)))
           (make-directory (expand-file-name "github-ro-mcp" dir))
           (with-temp-file (expand-file-name "github-ro-mcp/bearer" dir)
             (insert "k3y\n"))
           (should (equal (my-agent-launch--mcp-servers
                           (list :mcp '(github-ro other)))
                          '(((name . "github-ro") (type . "http")
                             (url . "http://127.0.0.1:7332/mcp")
                             (headers ((name . "Authorization")
                                       (value . "Bearer k3y"))))
                            ((name . "other") (type . "http")
                             (url . "http://127.0.0.1:7400/mcp")
                             (headers)))))
           (should (equal started '("github-ro-mcp.service")))
           (delete-file (expand-file-name "github-ro-mcp/bearer" dir))
           (should-error (my-agent-launch--mcp-servers
                          (list :mcp '(github-ro)))
                         :type 'user-error))
       (delete-directory dir t)))))

(provide 'desktop-agent-launch-tests)
;;; desktop-agent-launch-tests.el ends here

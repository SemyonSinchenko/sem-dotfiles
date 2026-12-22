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
                       :secrets '((BENCH_AWS . "AWS_ACCESS_KEY_ID"))
                       :ssh '(aws-fs-benchmark)
                       :mounts '(("~/data" . ro))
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

(ert-deftest desktop-agent-launch-plan-podman ()
  "The podman plan passes variable names only."
  (desktop-agent-launch-tests--with-registry
   (let* ((state (list :root "/p/" :agent "claude@personal"
                       :isolation 'podman
                       :secrets '((BENCH_AWS . "AWS_ACCESS_KEY_ID"))))
          (plan (my-agent-launch--plan state)))
     (should (equal (plist-get plan :program) "run-claude"))
     (should (equal (plist-get plan :args)
                    '("--acp" "--account" "personal"
                      "--env" "AWS_ACCESS_KEY_ID")))
     (should-not (string-match-p "Infra/AWS"
                                 (my-agent-launch--plan-text state))))))

(ert-deftest desktop-agent-launch-plan-guix ()
  "The guix plan preserves only the chosen variables."
  (desktop-agent-launch-tests--with-registry
   (let ((plan (my-agent-launch--plan
                (list :root "/p/" :agent "dsh@work" :isolation 'guix
                      :secrets '((ZAI_API_KEY . "ZAI_API_KEY"))
                      :mounts '(("/data" . ro) ("/out" . rw))))))
     (should (member "--preserve=^ZAI_API_KEY$" (plist-get plan :args)))
     (should (member "--expose=/data" (plist-get plan :args)))
     (should (member "--share=/out" (plist-get plan :args)))
     (should (equal (last (plist-get plan :args) 3)
                    '("dsh" "--profile" "acp"))))))

(provide 'desktop-agent-launch-tests)
;;; desktop-agent-launch-tests.el ends here

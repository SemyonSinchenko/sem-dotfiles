;;; secrets/registry.sexp — secret registry. DATA ONLY.
;;;
;;; There are no values here and never will be. The file is read only via
;;; `read` (Guile and Emacs), never via load/eval.
;;;
;;; Initial version, assembled 2026-12-14 from a host inventory (secret
;;; usage scans and SSH/GPG command output). Statuses are preliminary:
;;;   live        in use
;;;   alias       same value under another name (:alias-of)
;;;   quarantine  probably dead: drop from the environment, revoke in 2 weeks
;;;   revoke      revoke at the provider and delete
;;;   eval        needs a human decision (:question)
;;; :rotated unknown — date of the last rotation is unknown (most likely
;;; never).
;;; Consumers squashfs-root (AnythingLLM) and the mlflow venv are false
;;; positives and are not in the registry.

;;; ---------------------------------------------------------------- env

(secret DEEPSEEK_API_KEY
  :kind env
  :vault "AI/deepseek/DEEPSEEK_API_KEY"
  :registered-at ((provider "platform.deepseek.com")
                  (server-env "sem-assistant" "DEEPSEEK_API_KEY"))
  ;; ocr: api_key_cmd in dotfiles/opencodereview/config.json (--provider deepseek).
  :consumers (emacs-desktop ocr run-claude run-codex run-dsh run-pa run-pi
              agent:dsh@work agent:dsh@personal
              server:sem-assistant project:org-roam-ladybug)
  :copies ("~/.config/anythingllm-desktop/storage/.env"
           "~/.opencodereview/config.json (until the reconfigure replaces it)")
  :rotate-every 90
  :rotated unknown
  :status live)

(secret OPENROUTER_API_KEY
  :kind env
  :vault "AI/openrouter/OPENROUTER_API_KEY"
  :registered-at ((provider "openrouter.ai/keys"))
  :consumers (emacs-desktop run-claude run-codex run-dsh run-pa run-pi)
  :copies ("~/.config/anythingllm-desktop/storage/.env")
  :rotate-every 90
  :rotated unknown
  :status live)

(secret OPENROUTER_KEY
  :kind env
  :alias-of OPENROUTER_API_KEY
  :consumers (project:sem-assistant-el)
  :note "Same value as OPENROUTER_API_KEY (sha256 8922f5debffb). Switch the project's docker-compose to ${OPENROUTER_API_KEY}, then delete the alias."
  :status alias)

(secret ZAI_API_KEY
  :kind env
  :vault "AI/z-ai/ZAI_API_KEY"
  :registered-at ((provider "z.ai"))
  ;; emacs-ide: the ECA server it starts (dotfiles/eca/config.json).
  ;; ocr: api_key_cmd in dotfiles/opencodereview/config.json (z.ai coding plan).
  :consumers (emacs-desktop emacs-ide ocr run-claude run-codex run-dsh run-pa run-pi
              agent:dsh@work agent:dsh@personal)
  :copies ("~/.config/anythingllm-desktop/storage/.env"
           "~/.config/eca/config.json (until the reconfigure replaces it)"
           "~/.opencodereview/config.json (until the reconfigure replaces it)")
  :rotate-every 90
  :rotated unknown
  :status live)

(secret CLAUDE_KEY
  :kind env
  :vault "AI/anthropic-api-helix/CLAUDE_KEY"
  :registered-at ((provider "console.anthropic.com"))
  :consumers (helix)
  :note "The only consumer is ~/.config/helix/languages.toml; hx was last run on 2025-08-25. Not needed (the human, 2026-12-21): revoke at the provider, delete the KeePassXC entry, then remove this form."
  :rotated unknown
  :status revoke)

(secret MINIMAX_API_KEY
  :kind env
  :vault "AI/minimax/MINIMAX_API_KEY"
  :registered-at ((provider "minimax"))
  :consumers ()
  :copies ("~/.config/anythingllm-desktop/storage/.env"
           "~/.config/eca/config.json~")
  :note "Only AnythingLLM (unused) and a backup of the eca config. Not needed (the human, 2026-12-21): revoke at the provider, delete the KeePassXC entry, then remove this form."
  :rotated unknown
  :status revoke)

(secret GPT_KEY
  :kind env
  :vault "AI/openai/GPT_KEY"
  :registered-at ((provider "platform.openai.com"))
  :consumers ()
  :note "Nowhere except .profile. Not needed (the human, 2026-12-21): revoke at the provider, delete the KeePassXC entry, then remove this form."
  :rotated unknown
  :status revoke)

(secret OLLAMA_API_KEY
  :kind env
  :vault "AI/ollama/OLLAMA_API_KEY"
  :registered-at ((provider "ollama.com"))
  :consumers ()
  :note "Nowhere except .profile; ollama last appears in history on 2026-04-24. Not needed (the human, 2026-12-21): revoke at the provider, delete the KeePassXC entry, then remove this form."
  :rotated unknown
  :status revoke)

(secret COPILOT_OAUTH_TOKEN
  :kind env
  :vault "AI/github-copilot/COPILOT_OAUTH_TOKEN"
  :registered-at ((provider "github.com/settings/applications"))
  :consumers ()
  :note "Nowhere except .profile. An OAuth token in env. Not needed (the human, 2026-12-21): revoke at the provider, delete the KeePassXC entry, then remove this form."
  :rotated unknown
  :status revoke)

(secret BAILIAN_CODING_PLAN_API_KEY
  :kind env
  :vault "AI/alibaba-bailian/BAILIAN_CODING_PLAN_API_KEY"
  :registered-at ((provider "bailian.console.aliyun.com"))
  :consumers ()
  :note "Nowhere except .profile. Not needed (the human, 2026-12-21): revoke at the provider, delete the KeePassXC entry, then remove this form."
  :rotated unknown
  :status revoke)

(secret GITHUB_RO_MCP_TOKEN
  :kind env
  :vault "Dev/GitHub/GITHUB_RO_MCP_TOKEN"
  :registered-at ((provider "github.com/settings/tokens"))
  ;; github-ro-mcp: the read-only GitHub MCP of the agents (home/mcp.scm);
  ;; the token never leaves the host.
  :consumers (github-ro-mcp)
  :note "Classic PAT, scopes repo + read:org; GitHub's default expiry of 30 days. C-c x u (sem-secrets-update) sets a new value."
  :rotate-every 30
  :rotated "2026-12-23"
  :expires "2027-01-22"
  :status live)

;;; ---------------------------------------------------------------- ssh

(secret github-auth
  :kind ssh-auth
  :vault "Dev/GitHub/auth"
  :public "secrets/ssh/github-auth.pub"
  :public-fingerprint "SHA256:0b+nGUfa1g6nCcA2ZBm2H7MpmIGxgwcda0Vkn2iVWo8"
  :registered-at ((github-account-key "main" 99129948))
  :consumers (git:github)
  ;; Directories where git uses this key (includeIf).  Default: all clones
  ;; in ~/github/; when split into per-repository keys, each deploy key
  ;; gets its own :git-dirs.
  :git-dirs ("~/github/")
  :note "Added about 2 years ago, never rotated, permanently loaded in gcr-ssh-agent. ~/.ssh/config has a typo: Host hithub. Plan: split into github-push and github-sign."
  :rotate-every 30
  :rotated unknown
  :status live)

(secret hetzner-vps
  :kind ssh-auth
  :vault "Infra/VPS/hetzner/SEM_ASSISTANT"
  :public "secrets/ssh/hetzner-vps.pub"
  :public-fingerprint "SHA256:SJdfBGfgbhPEzR96w9bAkbkK6zsq/72Yxd3i0P9aDVw"
  :registered-at ((authorized-keys "root@37.27.243.116"))
  :consumers (ssh:root@37.27.243.116 server:sem-assistant)
  :rotate-every 90
  :rotated "2026-04-14"
  :note "Confirmed by the human: key for the VPS running sem-assistant-el. Date taken from the key comment; never rotated. To rotate: add the new key to authorized_keys, test login, remove the old one — do not lose access to the server."
  :status live)

(secret ruvds
  :kind ssh-auth
  :vault "Infra/VPS/ruvds/SNIKKET"
  :public "secrets/ssh/ruvds.pub"
  :public-fingerprint "SHA256:5wy0+OYnbukIE4DZUHJivsfp/EVaTes7oObDVWbqYt4"
  :registered-at ((authorized-keys "root@45.142.36.163"))
  :consumers (ssh:root@45.142.36.163 server:snikket)
  :note "The RuVDS VPS runs the Snikket XMPP server (Dino is its client); confirmed alive by the human 2026-12-20. RSA-4096; to rotate to ed25519: add the new key to authorized_keys, test login, remove the old one."
  :rotated unknown
  :status live)

(secret aws-fs-benchmark
  :kind ssh-auth
  :vault "Infra/AWS/fs-benchmark"
  :registered-at ((aws-ec2-key-pair "fs-benchmark"))
  :consumers (ssh:ec2-54-89-97-36.compute-1.amazonaws.com)
  :question "Is the benchmark instance still needed? If not, delete the key pair in AWS."
  :rotated unknown
  :status quarantine)

;;; AWS: admin access key (IAM, full rights), for the aws CLI of the
;;; human only.  The only consumer is the aws wrapper, so no agent launcher
;;; receives these keys; no ~/.aws/credentials file.  The region is set in
;;; home/configs.scm.

(secret AWS_ACCESS_KEY_ID
  :kind env
  :vault "Infra/AWS/sem-admin/AWS_ACCESS_KEY_ID"
  :registered-at ((provider "https://console.aws.amazon.com/iam/"))
  :consumers (aws)
  :rotate-every 90
  :rotated "2026-12-20"
  :status live)

(secret AWS_SECRET_ACCESS_KEY
  :kind env
  :vault "Infra/AWS/sem-admin/AWS_SECRET_ACCESS_KEY"
  :registered-at ((provider "https://console.aws.amazon.com/iam/"))
  :consumers (aws)
  :rotate-every 90
  :rotated "2026-12-20"
  :status live)

;;; Nextcloud (Hetzner Storage Share).  The desktop client logs in through
;;; the browser (sem-nextcloud-setup, home/desktop.scm) and gets its own app
;;; password, kept in the Secret Service (KeePassXC); no registry entry.  To
;;; revoke it: Settings → Security → Devices & sessions.

(secret NEXTCLOUD_ACCOUNT_PASSWORD
  :kind env
  :vault "Infra/Nextcloud/login-password/NEXTCLOUD_ACCOUNT_PASSWORD"
  :registered-at ((provider "https://nx34152.your-storageshare.de/login"))
  :consumers (browser:nextcloud)
  :note "The web login of the Nextcloud account; no program gets it. The desktop client gets its own app password through the browser login."
  :rotated unknown
  :status live)

;;; ------------------------------------------- sem-assistant (VPS, Hetzner)
;;; The server is managed by its own repository (make rollout / make
;;; rollback), not sysconfig. Listed here: secrets with copies in the
;;; server's .env, and their clients on this machine and the phone.
;;; Rotation = update .env on the server + make rollout + update clients.

(secret WEBDAV_PASSWORD
  :kind env
  :vault "Infra/sem-assistant/webdav/WEBDAV_PASSWORD"
  :registered-at ((server-env "sem-assistant" "WEBDAV_PASSWORD"))
  ;; rclone:semdav: the remote is defined in home/configs.scm (URL, user)
  ;; and used by the semsync alias.
  ;; copy:proton-pass: Proton Pass holds the passwords of accounts (browser
  ;; autofill, sync); KeePassXC holds the keys of dev tooling.  This
  ;; password is in both, so a rotation updates both.
  :consumers (rclone:semdav phone:orgzly browser:organice copy:proton-pass)
  :copies ("~/.config/rclone/rclone.conf (obscured; the remote now comes from RCLONE_CONFIG_SEMDAV_*: delete after the reconfigure)")
  :question "Where else was the password entered (phone, browser)?"
  :rotate-every 90
  :rotated unknown
  :status live)

(secret ORGNOTE_API_TOKEN
  :kind env
  :vault "Infra/sem-assistant/orgnote/ORGNOTE_API_TOKEN"
  :registered-at ((server-env "sem-assistant" "ORGNOTE_API_TOKEN"))
  :consumers (orgnote-cli)
  :question "Is the token shared by the server and orgnote-cli, or does the client have its own (~/.orgnote/config.toml)?"
  :rotated unknown
  :status eval)

(secret sem-assistant-git-sync
  :kind ssh-auth
  :vault unknown
  :file "server:/root/.ssh/id_rsa (in the emacs container)"
  :registered-at ((git-remote unknown))
  :consumers (server:sem-assistant)
  :note "Deploy key of the server, scoped to one repository (the human, 2026-12-21): revoke it and issue a new one; then register the new key with a :vault."
  :rotated unknown
  :status revoke)

;;; ---------------------------------------------------------------- gpg

(secret gpg-git-signing
  :kind gpg
  :vault "Dev/GitHub/gpg"
  :fingerprint "601B77EFDFAEE1712604D66A302AE33B2F4269CB"
  :registered-at ((github-gpg-key unknown)
                  (keyserver "hkps://keyserver.ubuntu.com")
                  (keyserver "hkps://keys.openpgp.org")
                  (provider "https://id.apache.org"))
  :consumers (git:commit-signing app:penguin-mail)
  :note "user.signingkey points to the encryption subkey 6A8E2E93B67D219B. Kept (the human, 2026-12-22): changing the maintainer key would alarm downstream users. Set in home/secrets.scm; the passphrase is cached in the Secret Service by pinentry-gnome3. Also signs mail from ssinchenko@apache.org: Penguin Mail runs gpg --local-user <sender address>, so the key needs that user ID. Published on the keyservers and as the OpenPGP fingerprint at id.apache.org (people.apache.org/keys)."
  :expires "2029-08-24"
  :rotated "2026-08-25"
  :status live)

(secret gpg-maven-graphframes
  :kind gpg
  :vault "OSS/Maven/io.graphframes/graphframes/pgp"
  :fingerprint "E8497197A13D835014C7D399A152C325DF082D33"
  :registered-at ((keyserver unknown) (github-actions-secret unknown))
  :consumers (publish:maven:graphframes)
  :note "Release signing key of sbt-ci-release (CI secrets PGP_SECRET, PGP_PASSPHRASE): signs io.graphframes artifacts on Maven Central (0.12.1-0.12.3, checked via .asc 2026-12-21). The laptop needs only the KeePassXC copy."
  :expires "2028-06-09"
  :rotated "2025-06-10"
  :status live)

(secret gpg-maven-safetensors-spark
  :kind gpg
  :vault "OSS/Maven/io.github.semyonsinchenko/safetensors-spark/pgp"
  :fingerprint "9967FA76E3BB63AB1EFE03CE377E918F466E0CA2"
  :registered-at ((keyserver unknown) (github-actions-secret unknown))
  :consumers (publish:maven:safetensors-spark)
  :note "Signs io.github.semyonsinchenko:safetensors-spark-* 0.0.1-0.0.2 on Maven Central (checked via .asc 2026-12-21). The CI secrets backup has no PGP_SECRET/PGP_PASSPHRASE: the KeePassXC entry gets the key exported from the local gpg and its passphrase."
  :expires "2029-02-22"
  :rotated "2026-02-23"
  :status live)

(secret gpg-maven-spark-second-string
  :kind gpg
  :vault "OSS/Maven/io.github.semyonsinchenko/spark-second-string/pgp"
  :fingerprint "8973D9350DC2C7107BC66544E1514F9FF4D6FE1F"
  :registered-at ((keyserver unknown) (github-actions-secret unknown))
  :consumers (publish:maven:spark-second-string)
  :note "Signs io.github.semyonsinchenko:spark-second-string-* 0.0.1-0.0.2 on Maven Central (checked via .asc 2026-12-21); LONG_ID of the CI secrets backup. The PGP_SECRET of the CI secrets backup holds only the public key: the KeePassXC entry gets the key exported from the local gpg. Whether the GitHub Actions secret holds the secret key is unknown (CI secrets cannot be read back); check at the next release. PGP_PASSPHRASE of that backup is the key's passphrase (checked 2026-12-21)."
  :expires "2029-06-03"
  :status live)

;;; ---------------------------------------------------------------- mail
;;; Penguin Mail (home/desktop.scm) keeps each password as its own Secret
;;; Service item, created in the group root when the account is added:
;;; attributes service=penguin-mail-imap, username=<account id> (incoming)
;;; or <account id>/smtp (an outgoing server with its own password).  The
;;; item's password is then replaced by a KeePassXC reference
;;; {REF:P@I:<UUID of the :vault entry>}; KeePassXC resolves it when an
;;; application reads the secret, so the value lives once, in :vault.

(secret mail-startmail
  :kind file
  :vault "ASF/ASF-LDAP/START_MAIL_APP_PASSWORD"
  :registered-at ((provider "https://www.startmail.com"))
  :consumers (app:penguin-mail browser:startmail)
  :note "App password of the StartMail mailbox (not the web login): IMAP imap.startmail.com:993, TLS. Penguin Mail reads it through its item (service penguin-mail-imap, username <account id>) holding {REF:P@I:<UUID of this entry>}."
  :rotated unknown
  :status live)

(secret asf-ldap
  :kind file
  :vault "ASF/ASF-LDAP/LDAP"
  :registered-at ((provider "https://id.apache.org"))
  :consumers (app:penguin-mail browser:asf)
  :note "ASF LDAP account ssinchenko. Outgoing mail of ssinchenko@apache.org: SMTP mail-relay.apache.org:465, TLS, AUTH PLAIN. Penguin Mail reads it through its item (service penguin-mail-imap, username <account id>/smtp) holding {REF:P@I:<UUID of this entry>}."
  :rotated unknown
  :status live)

;;; ---------------------------------------------------------------- files

;;; Maven Central: one account (login through GitHub), one user token per
;;; project, each in the CI secrets (sbt-ci-release: SONATYPE_USERNAME,
;;; SONATYPE_PASSWORD) of that project's repository.  KeePassXC: one group
;;; per project, OSS/Maven/<namespace>/<project>/, holding
;;;   central-token  user name and password of the user token;
;;;   pgp            the key's passphrase as the password, the armored secret
;;;                  key export and the revocation certificate as attachments.

(secret maven-central-token-graphframes
  :kind file
  :vault "OSS/Maven/io.graphframes/graphframes/central-token"
  :registered-at ((provider "central.sonatype.com") (github-actions-secret unknown))
  :consumers (publish:maven:graphframes)
  :note "Namespace io.graphframes. The backup was a .txt in ~/Nextcloud/Backup/OSS (synced to the cloud): reissue after the move."
  :rotate-every 90
  :rotated unknown
  :status live)

(secret maven-central-token-safetensors-spark
  :kind file
  :vault "OSS/Maven/io.github.semyonsinchenko/safetensors-spark/central-token"
  :registered-at ((provider "central.sonatype.com") (github-actions-secret unknown))
  :consumers (publish:maven:safetensors-spark)
  :note "Namespace io.github.semyonsinchenko. The backup was a .txt in ~/Nextcloud/Backup/OSS (synced to the cloud): reissue after the move."
  :rotate-every 90
  :rotated unknown
  :status live)

(secret maven-central-token-spark-second-string
  :kind file
  :vault "OSS/Maven/io.github.semyonsinchenko/spark-second-string/central-token"
  :registered-at ((provider "central.sonatype.com") (github-actions-secret unknown))
  :consumers (publish:maven:spark-second-string)
  :note "Namespace io.github.semyonsinchenko. The backup was a .txt in ~/Nextcloud/Backup/OSS (synced to the cloud): reissue after the move."
  :rotate-every 90
  :rotated unknown
  :status live)

(secret kitsu-auth
  :kind file
  :vault "Personal/KITSU_APP"
  :consumers (emacs-desktop)
  :note "kitsu.app login (UserName + password) of the Emacs Desktop: desktop-kitsu.el reads it through the Secret Service (my-desktop-kitsu-secret-path)."
  :rotated unknown
  :status live)

;;; ---------------------------------------------------------- oauth-state
;;; Not stored in KeePassXC: refresh tokens are reissued on refresh.
;;; They live in the account's state directory, mounted only into its
;;; container.

(secret claude@work
  :kind oauth-state
  :state-dir "~/.claude"
  :consumers (agent:claude@work)
  :status live)

(secret claude@personal
  :kind oauth-state
  :state-dir "~/.claude-personal"
  :consumers (agent:claude@personal)
  :status live)

;;; Generated on the machine, not a login: nothing to restore from KeePassXC.

(secret SEARXNG_SECRET
  :kind oauth-state
  :state-dir "~/.local/state/searxng"
  :consumers (searxng)
  :note "searxng.env there. Signs SearXNG's own image-proxy URLs and cookies; SearXNG listens on 127.0.0.1 only and has no login. Generated on first start by sem-searxng-prepare (home/configs.scm); to rotate, delete searxng.env and restart searxng. The old ~/searxng (settings.yml, searxng.env) holds the previous keys: delete it after the move."
  :status live)

;;; Accounts of the other agents (default: every sem-dev-container agent,
;;; two profiles each).  New directories go under ~/.local/state/agents/;
;;; claude still uses the old ~/.claude*, moving it is a migration step.

(secret codex@work      :kind oauth-state :state-dir "~/.local/state/agents/codex@work"      :consumers (agent:codex@work)      :status live)
(secret codex@personal  :kind oauth-state :state-dir "~/.codex"                              :consumers (agent:codex@personal)  :note "Currently ~/.codex (run-codex)." :status live)
(secret dsh@work        :kind oauth-state :state-dir "~/.local/state/agents/dsh@work"        :consumers (agent:dsh@work)        :status live)
(secret dsh@personal    :kind oauth-state :state-dir "~/.dsh"                                :consumers (agent:dsh@personal)    :note "Currently ~/.dsh (run-dsh)." :status live)
(secret pi@work         :kind oauth-state :state-dir "~/.local/state/agents/pi@work"         :consumers (agent:pi@work)         :status live)
(secret pi@personal     :kind oauth-state :state-dir "~/.pi"                                 :consumers (agent:pi@personal)     :note "Currently ~/.pi (run-pi)." :status live)
(secret prime@work      :kind oauth-state :state-dir "~/.local/state/agents/prime@work"      :consumers (agent:prime@work)      :status live)
(secret prime@personal  :kind oauth-state :state-dir "~/.prime"                              :consumers (agent:prime@personal)  :note "Currently ~/.prime (run-pa)." :status live)

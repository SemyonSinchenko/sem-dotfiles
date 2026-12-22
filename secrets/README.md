# secrets/ — secret registry (no values)

Values live only in KeePassXC, in `~/Nextcloud/sem.kdbx`
(`%keepassxc-database` in `home/desktop.scm`). Nextcloud syncs it to the
phone; it is never in git (`*.kdbx` in `.gitignore` and the `forbidden-files`
hook). Restoring the system needs the repository and this file.
Programs get values from KeePassXC over the Secret Service (D-Bus
`org.freedesktop.secrets`), not from the file: KeePassXC is the session's
Secret Service (oo7 is masked by `home/desktop.scm`) and the database must be
unlocked. This directory holds metadata: what each secret
is, where it lives in the database, who consumes it, where it is registered and
when to rotate it.

## Database layout: the Secret Service group

KeePassXC exposes one group of the database over the Secret Service
(Database Settings → Secret Service Integration): `Root/Secret-Service-Integration`.
Programs see only that group, and KeePassXC resolves the `Path` attribute
relative to it. Two levels inside it:

* entries **directly** in the group are the applications' own tokens (Chrome
  and Slack "Safe Storage", portal tokens, the Nextcloud client): KeePassXC
  puts every item an application creates there. Disposable;
* **subgroups** hold the secrets that programs read by `:vault`: every `env`
  secret and `kitsu-auth`. `:vault "AI/deepseek/DEEPSEEK_API_KEY"` is the
  entry `Root/Secret-Service-Integration/AI/deepseek/DEEPSEEK_API_KEY`
  (`secret-tool lookup Path /AI/deepseek/DEEPSEEK_API_KEY`).

Everything else (SSH and GPG keys, Maven tokens, logins only the human uses)
stays outside, at `Root/<:vault>`, invisible to Secret Service clients.
`sem-kdbx-check` follows the same rule: an `env` entry outside the group is
an error.

| File | What | Written by |
|---|---|---|
| `registry.sexp` | the registry: forms `(secret NAME :key value …)` | human, `sem-secrets.el` |
| `value-hashes.tsv` | length and first 12 hex chars of the sha256 of env-secret values (taken on the host); used to check KeePassXC entries during recovery | human |
| `rotation.org` | rotation tasks; generated from the registry, **not stored in git** | `sem-secrets-generate-rotation` |
| `ssh/<name>.pub` | public halves of SSH keys (appear on registration/rotation) | `sem-secrets.el` |

## Reading rule

The registry is **pure data**. Guix (`sem/secrets/registry.scm`) and Emacs
(`sem-secrets.el`) read it only via `read`. `load`, `eval` and
`primitive-load` are never used (the test
`secrets-test-code-in-registry-not-executed` checks this). Any form other than
`(secret …)` is a read error.

## Form schema

| Key | Type | Meaning |
|---|---|---|
| `:kind` | symbol | `env`, `ssh-auth`, `ssh-sign`, `gpg`, `file`, `oauth-state` |
| `:status` | symbol | `live`, `alias`, `quarantine`, `revoke`, `eval` (see below) |
| `:vault` | string | KeePassXC entry path "group/title"; no spaces, words joined by `-` (`Infra/Nextcloud/desktop-app-password`); checked on read. For secrets read by programs, relative to the Secret Service group (see above) |
| `:consumers` | list of symbols | who receives the secret (see "Consumers") |
| `:alias-of` | symbol | for `alias`: name of the secret whose value is provided |
| `:registered-at` | list | where it is registered: `(github-account-key "t" id)`, `(github-deploy-key "o/r" id)`, `(authorized-keys "host")`, `(provider "url")`, `(server-env "srv" "VAR")` |
| `:rotate-every` | number | days between rotations (absent — no task in rotation.org) |
| `:rotated` | string `"YYYY-MM-DD"` or `unknown` | last rotation (`unknown` → rotate now) |
| `:public`, `:public-fingerprint` | strings | path to the `.pub` in the repository and its SHA256 fingerprint |
| `:fingerprint` | string | fingerprint recorded during the inventory (for old keys) |
| `:git-dirs` | list of strings | directories for `includeIf "gitdir:…"` (ssh-auth) |
| `:signing-key` | symbol | ssh-sign secret for the same directories |
| `:state-dir` | string | state directory (`oauth-state`, agent accounts) |
| `:file`, `:copies`, `:expires`, `:note`, `:question` | — | informational; generators ignore them |

Unknown keys are read and ignored, so the schema can grow without code changes.

### Statuses

* `live` — in use, provided to consumers.
* `alias` — a second name for `:alias-of`: the consumer gets the target's value
  under its own name (`OPENROUTER_KEY` ← `AI/openrouter`).
* `quarantine` — suspected leak or unclear owner; provided to no one.
* `revoke` — to be revoked; provided to no one.
* `eval` — entries found during the inventory whose purpose the human has not
  confirmed yet (`:question`). They are neither provided nor rotated.

### Consumers

* no colon (`emacs-desktop`, `run-claude`, `rclone`) — a host command;
  a wrapper `~/.local/lib/sem-secrets/bin/<command>` is generated for it;
* `agent:<tool>@<profile>` — an agent account (`agents/accounts.scm`);
* `rclone:<remote>` — remote password in `RCLONE_CONFIG_<REMOTE>_PASS` (via `rclone obscure`);
* `git:github`, `ssh:<host>`, `ssh:<user>@<host>` — `~/.ssh/config` blocks
  (`@` sets `User`; github.com always gets `User git`);
* `project:…`, `server:…`, `phone:…`, `browser:…` — informational (for
  `sem-secrets-where` and rotation checklists); nothing is generated on the host.

## What is generated (home/secrets.scm)

* wrappers that hand keys to a process via `secret-tool lookup Path /<vault>`
  and `unset` all other env secrets;
* `~/.config/sem-dev-container/env/<launcher>.list` — variable **names only**;
* `~/.config/sem-dev-container/accounts.tsv` — account → state directory;
* `~/.config/git/config` (`includeIf`) and `~/.config/git/keys/*.inc`;
* `~/.ssh/config` and `~/.ssh/keys/*.pub`.

Removing a form from the registry removes the key from all consumers after
`guix home reconfigure`.

## Rotation

`M-x sem-secrets-rotate`, `sem-secrets-register`, `sem-secrets-where`. DONE in
`rotation.org` with `sem-secrets-org-mode` enabled updates `:rotated`.
Tests: `tests/sem-secrets/run.sh`.

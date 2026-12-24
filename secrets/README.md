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
| `:rotate-every` | positive integer | days between rotations (absent — no rotation by age) |
| `:rotated` | string `"YYYY-MM-DD"` or `unknown` | last rotation (`unknown` → rotate now) |
| `:expires` | string `"YYYY-MM-DD"` | the day the provider invalidates the value (a token with a lifetime, a key's expiry); see "Rotation" |
| `:public`, `:public-fingerprint` | strings | path to the `.pub` in the repository and its SHA256 fingerprint |
| `:fingerprint` | string | fingerprint recorded during the inventory (for old keys) |
| `:git-dirs` | list of strings | directories for `includeIf "gitdir:…"` (ssh-auth) |
| `:signing-key` | symbol | ssh-sign secret for the same directories |
| `:state-dir` | string | state directory (`oauth-state`, agent accounts) |
| `:file`, `:copies`, `:note`, `:question` | — | informational; generators ignore them |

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
* `app:<name>` — a desktop application that keeps its own Secret Service
  item (see "Application items that point to an entry");
* `project:…`, `server:…`, `phone:…`, `browser:…` — informational (for
  `sem-secrets-where` and rotation checklists); nothing is generated on the host.

## Application items that point to an entry

Some applications (Penguin Mail) store a password as their own Secret
Service item, looked up by attributes the application chooses, and cannot
be told a `Path`. KeePassXC puts such an item in the group root. To keep
the value in one place, the item's password is replaced in KeePassXC by a
reference to the registry entry: `{REF:P@I:<UUID>}`, where `<UUID>` is the
entry's UUID (Edit entry → Properties). KeePassXC resolves references when
an application reads a secret (`getEntrySecret`, 2.8.0) but refuses to
*store* one over D-Bus, so the reference is typed in the KeePassXC window.
A new value then goes only into the `:vault` entry. If the application
saves a password again (a re-typed password after a failed login), it
overwrites the reference with a copy; put the reference back.

## What is generated (home/secrets.scm)

* wrappers that hand keys to a process via `secret-tool lookup Path /<vault>`
  and `unset` all other env secrets;
* `~/.config/sem-dev-container/accounts.tsv` — account → state directory;
* `~/.config/git/config` (`includeIf`) and `~/.config/git/keys/*.inc`;
* `~/.ssh/config` and `~/.ssh/keys/*.pub`.

Removing a form from the registry removes the key from all consumers after
`guix home reconfigure`.

`validate-registry` (`sem/secrets/registry.scm`, run by `home/secrets.scm`)
rejects a bad `:kind`, `:status`, `:vault`, `:rotate-every`, `:rotated` or
`:expires`, so `guix home build` fails before a broken form reaches a host.

## Adding a secret

`C-c x a` in the Emacs Desktop (`M-x sem-secrets-register`) asks for the name,
the kind, the group (completion from the registry's `:vault` paths), the
consumers, the rotation period and the provider's expiry date, then the value
(`read-passwd`). The value goes into the KeePassXC that has the database
open, over the Secret Service: Emacs never asks for the database password and
the value never touches the disk. Only after that is the form appended to
`registry.sexp` and `rotation.org` regenerated.

* `env` entries, and `file` entries that programs read, are created inside
  `Root/Secret-Service-Integration`: KeePassXC creates the missing groups from
  the `Path` attribute. KeePassXC (2.7–2.8) then refuses to set the value in
  the same call (`Path` is a read-only attribute), so `sem-secrets` finds the
  new entry by `Path` and sets the value with `Item.SetSecret`.
* Other `file` entries (outside the group) and SSH keys go through
  `keepassxc-cli`, which asks for the database password and needs the groups
  to exist. `sem-secrets-store-backend` set to `keepassxc-cli` sends the
  `env` entries that way too (paths are prefixed with the group).

## Updating a value

`C-c x u` (`M-x sem-secrets-update`) picks an `env` or `file` secret of the
registry (annotated with kind, status, `:rotated`, `:expires` and vault
path), asks for the new value's expiry date and the value, and sets the
KeePassXC entry over the Secret Service (`Item.SetSecret` on the entry found
by `Path`; a missing entry is created as in `C-c x a`). Then `:rotated`
becomes today, `:expires` is replaced when a date was given, and a stub
(`:status eval`, a form written before the value exists) becomes `live`.
For an `env` secret the line in `value-hashes.tsv` is rewritten (`C-c x a`
adds one): length in characters and the first 12 hex digits of the sha256
of the UTF-8 value, computed the same way as `bin/sem-kdbx-check` (both are
tested against `tests/value-hashes/vectors.tsv`).

`C-c x d` (`M-x sem-secrets-dashboard`) lists the secrets by due date
(rotation or expiry minus the lead days): red when due or expired, yellow
within the lead days. `RET` where, `u` update, `m` mark rotated, `f` visit
the form, `g` refresh.

The other commands live under the same prefix: `C-c x r` rotate, `w` where is
it used, `m` mark rotated, `o` open `rotation.org`, `g` regenerate it, `f`
visit the registry.

## Rotation

A `live` secret gets a task in `rotation.org`, scheduled at the earlier of
`:rotated` + `:rotate-every` days and `:expires` minus
`sem-secrets-expiry-lead-days` (14); a secret with `:expires` also gets a
`DEADLINE` on the expiry day. A secret with neither key gets no task.

`M-x sem-secrets-rotate`, `sem-secrets-register`, `sem-secrets-where`. DONE in
`rotation.org` with `sem-secrets-org-mode` enabled (`C-c x o` turns it on)
updates `:rotated`; for a secret with `:expires` it also asks for the new
value's expiry date. Tests: `tests/sem-secrets/run.sh`.

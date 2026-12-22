# AGENTS.md — rules for agents working in this repository

You run in a dev container (sem-dev-container) or in a Guix sandbox (`dev/`).
You do not see the host and you do not touch it.

## Why this repo exists, and what goes into git
This repo plus the KeePassXC database must be enough to restore the system
and to roll it back. Git holds only what that takes: recipes, services,
config, the secrets registry (no values), the OS image, the installer, and
the checks for changes. A possible public blog post would show the same
minimal surface.

**Not in git:** tasks, reports, logs, host inventory, one-off checklists,
notes, transcripts, agent memory. `.gitignore` is an allowlist: a new
top-level directory stays ignored until the human adds it. To extend the
allowlist, explain why the system cannot be restored or rolled back without
it.

**Language:** everything in git is in English: code, comments, docs, and
runtime messages. Files in `.agents/memory/` and reports to the human may be
in Russian.

## Memory: `.agents/memory/`
This memory is shared by all agents and all accounts. It is outside git and
lives only on the host disk. Do **not** use a tool's built-in memory (Claude
auto-memory, `~/.claude*/…/memory`, Codex memories, …): everything goes here.

| what | where |
|---|---|
| a fact, a decision of the human, an agreement about how to work | `notes/<slug>.md`, one idea per file; one line in `MEMORY.md` |
| a task report | `reports/<topic>.md` |
| long command output | `reports/logs/*.txt` |
| a task from the human | `tasks/` |
| steps for the host or a VM | a script in `tools/`, a checklist in `checklists/` (if the script is needed to restore the system, put it in `bin/` or `os/`, in git) |
| a patch for another repo (sem-dev-container) | `patches/<repo>/` |
| a host snapshot | `inventory/` |

`MEMORY.md` is the index. Read it when you start; it has one line per note.
If a note is out of date, fix it or delete it; don't add a new note next to
it. Memory holds no secret values: the same rules apply as for the repo.

## Allowed
* Edit code in `home/`, `sem/`, `agents/`, `os/`, `bin/`, `tests/`, `dev/`
  (`dev/guix-sandbox.sh` only with the human's consent). Write to
  `.agents/memory/`.
* Build anything through the pin: `guix time-machine -C channels.scm -- …`
  (`build`, `home build`, `home container`, `lint`, `refresh`).
* Check: `bin/sysconfig-check.sh`, or `run-check --guix volume --
  bin/sysconfig-check.sh`. List the LOUD flags for the human in your report:
  secrets, activation, new URLs, hooks.
* After every edit of a `.scm` file in `sem/`, `home/` or `agents/`, run the
  Guile linter on the changed files before you hand the work over:
  `bin/sysconfig-check.sh gulie FILE…` (a few seconds on a warm store). It
  reads every form, so it catches unbalanced parentheses and unbound
  variables that would otherwise surface only in a long build on the host.
  If Guix is not available, write `UNVERIFIED: gulie not run (no Guix)` in
  the report next to the changed files.

## Forbidden
* Committing, pushing, or changing `.git` (it is mounted read-only). The
  human commits the whole tree (`git add -A`; the `.gitignore` allowlist keeps
  it clean). In your report, list the changed paths, the LOUD flags, and a
  suggested commit message. Split the work into several commits only when
  the human asks.
* Putting into git anything that belongs in memory (see above), or pointing
  from code to memory files as a source of truth.
* Reading `~/.ssh`, `~/.gnupg`, `~/.config/gh`, `~/.aws`, KeePassXC databases (`*.kdbx`), credential files, or
  secret values. Writing secret values into the repo, into memory, or into the
  store (`plain-file`, `mixed-text-file` and `local-file` all go to the store).
* Executing the registry as code: `secrets/registry.sexp` is only `read`.
* Mounting someone else's venv read-write (`*.pth` files run at startup).
* Writing your own Guix: state outside git, version resolution, your own
  rollback. Use only a recipe, a `service-type`, a Guix mechanism, or a
  question to the human.
* Weakening the secret checks (`.gitleaks.toml`, `.pre-commit-config.yaml`,
  `.gitleaksignore`) without the human's explicit consent.
* Making up results. If you did not check something, write `UNVERIFIED` and
  what stopped you.

## How
* Back every claim about a package with a command run through the pin and its
  output; long output goes to `.agents/memory/reports/logs/`. Labels:
  VERIFIED / UNVERIFIED / GUESSED.
* Changes to sem-dev-container go in as a patch in
  `.agents/memory/patches/sem-dev-container/`: work on a copy, run its tests,
  produce a `git diff`.
* Runtime messages (activation, containers) are plain English: without a
  locale, Guile prints non-ASCII as `?`.
* Channel modules find their files with `(search-path %load-path "…")`, not
  `(current-filename)`. Non-module files under `-L .` must not end in `.scm`.
* Code comments must make sense on their own and never refer to reports in
  memory: a reader of the repository does not have them.
* Commands for the human to run on the host or in a VM (build, deploy,
  install, check, roll back) are given as `make` targets whenever the
  `Makefile` has one (`make help` lists them), e.g. `make os-deploy`, not
  `bin/install-os.sh build`; `make home-reconfigure`, not
  `guix time-machine … home reconfigure`. The targets carry the right
  defaults (the pin, `--no-offload`, `BUILD_NETWORK=host`). Give a raw
  command only when no target covers the step, and say so. The same goes
  for checklists in `.agents/memory/checklists/`.
* Every report to the human ends with a section of questions for the human.

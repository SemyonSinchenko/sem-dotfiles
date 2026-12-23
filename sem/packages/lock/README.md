# Lockfiles for the `sem` channel's applications

Each directory is one application. Hashes are taken from the lockfile itself
(`sem/build/lockfile.scm`); there is no separate "output hash".

| Directory | Ecosystem | How to regenerate (from the repository root) |
|---|---|---|
| `claude-agent-acp/` | npm (`package-lock.json` v3) | `cd sem/packages/lock/claude-agent-acp && $EDITOR package.json` (version) `&& npm install --package-lock-only --ignore-scripts --no-audit --no-fund` |
| `prettier/`, `orgnote-cli/`, `openspec/`, `eask/`, `basedpyright/` | npm (`package-lock.json` v3) | as for `claude-agent-acp/` |
| `aider/` | Python (`pylock.toml`, PEP 751) | `cd sem/packages/lock/aider && $EDITOR requirements.in && uv pip compile requirements.in --python-version 3.12 --python-platform x86_64-manylinux_2_28 --format pylock.toml -o pylock.toml --no-header` |
| `markitdown/`, `trafilatura/` | Python (`pylock.toml`) | as for `aider/`, plus `--only-binary :all:` |
| `metals-v2/` | JVM (`jars.tsv`: URL + sha256, coursier's classpath) | `CS=cs sem/packages/lock/metals-v2/update.sh <version>` (checks each jar against Maven Central's `.sha1`) |

Then bump `(version …)` in `sem/packages/apps.scm` and check:
`guix time-machine -C channels.scm -- build -L . <package>`.

Rules:
- `npm`/`uv` are used here only to **generate the lockfile**; they install
  nothing;
- `package-lock.json` must have no entries without `integrity`; in
  `pylock.toml` every package must have a wheel for `x86_64-manylinux`
  (sdists need a separate Guix recipe);
- npm install scripts are not run (like `--ignore-scripts`): a package that
  needs them does not belong here.

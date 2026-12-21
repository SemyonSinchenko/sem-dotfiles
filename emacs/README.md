# emacs/

The Emacs config (imported from the standalone `.emacs.d` repository; see
`README.org` and `AGENTS.md` here for the config itself).

`~/.emacs.d` is a symlink to this directory (`home/home.scm`,
out-of-store, so edits apply without a rebuild; `$SEM_EMACS_CONFIG`
overrides the path).

Code only.  State (history, databases, AI chats, telega, elfeed,
eln-cache, `custom.el`, `desktop-config-local.el`, login tokens) lives in
`~/.local/share/emacs/`: `early-init.el` sets `user-emacs-directory`
there, the daemons get it through `--init-directory`
(`home/services.scm`).  `.gitignore` here still lists the state names as
a safety net.

Packages and external programs come from the Guix profiles in
`home/emacs.scm` (IDE, Desktop, minimal).  `emacs-backup.timer` copies the
state that git cannot restore to `~/Nextcloud/Backup/emacs` daily.

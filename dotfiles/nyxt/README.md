# dotfiles/nyxt/ — Nyxt configuration and the Common Lisp environment

| File | What |
|---|---|
| `config.lisp` | Nyxt configuration; `home/desktop.scm` links it to `~/.config/nyxt/config.lisp` |
| `manifest.scm` | Lisp environment: SBCL, slynk, a few common libraries |

Nyxt itself is the `nyxt` package in `sem/packages/nyxt.scm`: built from a
pinned commit with SBCL and the WebKitGTK renderer, installed by
`home/desktop.scm`. SBCL and slynk are also in the home profile
(`home/home.scm`), and Emacs has `emacs-sly`.

## Environment

```sh
guix time-machine -C channels.scm -- shell -m dotfiles/nyxt/manifest.scm
rlwrap sbcl          # a plain REPL; or M-x sly in Emacs
```

## Changing the configuration

The file in `~/.config` is a read-only link into the store. Edit
`dotfiles/nyxt/config.lisp`, run `guix home reconfigure`, then the Nyxt
command `load-config-file` (or restart Nyxt).

## Sly into a running Nyxt

In Nyxt: `start-slynk` (port 4006; Emacs's own Sly uses 4005). In Emacs:
`M-x sly-connect RET localhost RET 4006`. The REPL then runs inside the
browser: `(nyxt:buffer-list)`, redefine commands, `describe-*`.
`stop-slynk` closes the port. The server listens on 127.0.0.1 only, but any
local process can connect to it and run code as you; stop it when done.

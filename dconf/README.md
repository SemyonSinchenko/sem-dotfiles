# dconf

Branches dumped from the host with `dconf dump <path>`; the file name is
the branch path joined with `-`. They are loaded by `home-dconf-service-type`
(`sem/services/dconf.scm`) via `dconf load /<path>/ < file`.

Removed during migration:
- `org-gnome-shell`: `app-picker-layout`, `command-history`,
  `last-selected-power-profile`, `welcome-dialog-last-shown-version` —
  state that GNOME rewrites itself;
- `org-gnome-shell`: all `[extensions/gsconnect…]` — device pairing data
  (certificate, id, addresses): credentials, not stored in the
  repository;
- `org-gnome-desktop-wm-keybindings` — empty dump.

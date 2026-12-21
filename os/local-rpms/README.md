# os/local-rpms/

RPMs without a repository for `os/Containerfile` (LocalPackage). The RPMs
themselves are not stored in git (`/.gitignore`): the human puts them here
before `podman build`.

| file | source | purpose |
|---|---|---|
| `cnijfilter2-6.30-1.x86_64.rpm` | Canon website (printer driver) | CUPS filters: needed by the system cupsd, hence OS-IMAGE |

The host's other LocalPackages (keeper, memospot, photocraft, proton-pass)
don't go into the image: Flatpak, web version, or dropped.

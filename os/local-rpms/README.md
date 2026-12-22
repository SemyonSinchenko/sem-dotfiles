# os/local-rpms/

RPMs without a repository for `os/Containerfile` (LocalPackage). The RPMs
themselves are not stored in git (`/.gitignore`): the human puts them here
before `podman build`. `SHA256SUMS` (in git) pins each one: the build
installs an RPM only if its exact file name is listed there and the hash
matches. A new version means a new line in `SHA256SUMS`.

| file | source | purpose |
|---|---|---|
| `keeperpasswordmanager-18.7.0-1.x86_64.rpm` | https://download.keepersecurity.com/desktop_electron/ (hash from its `SHASUM256.txt`) | work password manager; no Guix package or Flatpak in use |

The host's other LocalPackages don't go into the image: photocraft comes
from Guix (sem/packages/binaries.scm), proton-pass from Flatpak
(home/flatpak.scm), memospot is dropped together with memos, and
cnijfilter2 (Canon driver) is dropped: the printer is used over Wi-Fi,
driverless (IPP).

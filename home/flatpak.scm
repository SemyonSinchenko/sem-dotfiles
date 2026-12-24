;;; home/flatpak.scm — Flatpak applications.  --user only: system-wide
;;; installations are migrated in a separate step.  Overrides are in
;;; flatpak/overrides/<id>.  LibreWolf, KeePassXC, Nextcloud, OpenComic,
;;; Gephi, Vesktop, Mindustry, Krita, digiKam, Dino, GIMP, Inkscape,
;;; RawTherapee, LibreOffice and Stellarium come from Guix
;;; (home/desktop.scm), Warzone 2100 too (home/games.scm).  Penguin Mail
;;; (home/desktop.scm) replaces Evolution.

(define-module (home flatpak)
  #:use-module (gnu services)
  #:use-module (guix gexp)
  #:use-module (sem services flatpak)
  #:export (%flatpak-services))

(define %repo
  ;; canonicalize: with `-L .` search-path yields "./home/..." (seen in a VM: ~/.emacs.d -> ./emacs)
  (canonicalize-path (dirname (dirname (search-path %load-path "home/flatpak.scm")))))

(define (override id)
  (local-file (string-append %repo "/flatpak/overrides/" id)
              (string-append "flatpak-override-" id)))

(define %keep
  ;; networked and/or proprietary code, or not in Guix
  '("com.google.Chrome" "com.slack.Slack" "us.zoom.Zoom"
    "com.valvesoftware.Steam" "org.telegram.desktop"
    "com.protonvpn.www" "me.proton.Pass"
    "com.transmissionbt.Transmission"
    "org.videolan.VLC" "com.github.flxzt.rnote" "org.shotcut.Shotcut"
    ;; Packet needs libadwaita >= 1.9 (Guix has 1.8); ProtonVPN needs
    ;; Proton's Python libraries packaged first.
    "io.github.nozwock.Packet" "net.nokyan.Resources"
    "io.github.focustimerhq.FocusTimer"
    ;; A second Chromium-based browser next to Chrome (the human's choice).
    "org.chromium.Chromium"))

(define %keep-from-fedora
  ;; Apps that only Fedora's registry has (not on Flathub).  XSane, the
  ;; scanner front end: moving it to Guix (SANE backends, device access)
  ;; is postponed.
  '("org.sane_project.xsane"))

(define %with-override
  '("us.zoom.Zoom"))

(define %flatpak-services
  (list
   (service home-flatpak-service-type
            (home-flatpak-configuration
             (apps (append
                    (map (lambda (id)
                           (flatpak-app
                             (id id)
                             (override (and (member id %with-override)
                                            (override id)))))
                         %keep)
                    (map (lambda (id)
                           (flatpak-app (id id) (remote "fedora")))
                         %keep-from-fedora)))
             ;; Fedora's OCI registry, under the name Silverblue gives it
             ;; system-wide.
             (remotes '(("flathub"
                         . "https://dl.flathub.org/repo/flathub.flatpakrepo")
                        ("fedora" . "oci+https://registry.fedoraproject.org")))
             (global-override (override "global"))))))

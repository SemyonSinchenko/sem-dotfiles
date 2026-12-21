;;; home/flatpak.scm — Flatpak applications.  --user only: system-wide
;;; installations are migrated in a separate step.  Overrides are in
;;; flatpak/overrides/<id>.  LibreWolf, KeePassXC, Nextcloud, OpenComic,
;;; Gephi, Vesktop, Mindustry, Krita, digiKam and Dino come from Guix
;;; (home/desktop.scm), Warzone 2100 too (home/games.scm).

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
    "com.protonvpn.www"
    "org.gnome.Evolution" "com.transmissionbt.Transmission"
    "org.videolan.VLC" "com.github.flxzt.rnote" "org.shotcut.Shotcut"
    ;; Packet needs libadwaita >= 1.9 (Guix has 1.8); ProtonVPN needs
    ;; Proton's Python libraries packaged first.
    "io.github.nozwock.Packet" "net.nokyan.Resources"
    "io.github.focustimerhq.FocusTimer"))

(define %with-override
  '("us.zoom.Zoom"))

(define %flatpak-services
  (list
   (service home-flatpak-service-type
            (home-flatpak-configuration
             (apps (map (lambda (id)
                          (flatpak-app
                            (id id)
                            (override (and (member id %with-override)
                                           (override id)))))
                        %keep))
             (global-override (override "global"))))))

;;; home/warzone-mods.sexp — Warzone 2100 mods of this machine.
;;;
;;; Pure data, read with `read' by home/games.scm (never loaded or
;;; evaluated).  One form per mod:
;;;   (mod NAME :type TYPE :url "URL" :sha256 "BASE32"
;;;        :wz-min "VERSION" :wz-tested "VERSION")
;;; TYPE is where Warzone looks for it: autoload, global, multiplay, music
;;; (kept per Warzone version, mods/<version>/<type>/) or campaign
;;; (mods/campaign/).  :sha256 comes from `guix download URL'.
;;; :wz-min is the oldest Warzone the mod supports; :wz-tested is the
;;; newest one it was tried with, as a prefix ("4.7" covers 4.7.x).
;;; When the Guix pin brings a Warzone outside that range, evaluating
;;; home.scm fails and names the mod: try the mod with the new version,
;;; then raise :wz-tested, or remove the mod.
;;;
;;; Example (not a real mod):
;;;   (mod example-balance :type multiplay
;;;        :url "https://example.org/example-balance.wz"
;;;        :sha256 "0000000000000000000000000000000000000000000000000000"
;;;        :wz-min "4.6.0" :wz-tested "4.7")

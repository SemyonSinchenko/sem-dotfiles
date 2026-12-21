;;; home/openmw-mods.sexp — OpenMW: the game, its mods and the load order.
;;;
;;; Pure data, read with `read' by home/openmw.scm (never loaded or
;;; evaluated).  Forms:
;;;
;;;   (game :directory "DIR" :content ("X.esm" ...) :archives ("X.bsa" ...))
;;;     The Morrowind installation (licensed files, never copied): DIR is
;;;     relative to $HOME; its "Data Files" is the first data directory and
;;;     its Morrowind.ini gives the fallback values (openmw-iniimporter).
;;;
;;;   (mod NAME :archive "FILE" :sha256 "BASE32" :source "URL"
;;;        :data ("SUBDIR" ...) :content ("X.esp" ...)
;;;        :openmw-min "VERSION" :openmw-tested "VERSION")
;;;     FILE is the archive as downloaded, kept in the Nextcloud folder
;;;     Games/OpenMW/mods (Nexus needs a login, so nothing is fetched).
;;;     :sha256 is `guix hash FILE'.  :data lists the data directories
;;;     inside the archive, in order ("" is the archive root); :content
;;;     the plugins the mod brings.  :openmw-tested is a prefix ("0.51"
;;;     covers 0.51.x).  Mods are data directories in the order of this
;;;     file.
;;;
;;;   (load-order "X.esp" ...)
;;;     The plugins of all mods, in load order (after the game's).
;;;
;;; Checked when the mods are built: the hash, every :data directory and
;;; every :content plugin.  An OpenMW outside a mod's tested range stops
;;; `guix home reconfigure' and names the mod.

(game :directory ".var/app/com.valvesoftware.Steam/.local/share/Steam/steamapps/common/Morrowind"
      :content ("Morrowind.esm" "Tribunal.esm" "Bloodmoon.esm")
      :archives ("Morrowind.bsa" "Tribunal.bsa" "Bloodmoon.bsa"))

(mod patch-for-purists
     :archive "Patch for Purists 45096 5.0.7 2026-09-30T01-36Z Le0Pe4QA.7z"
     :sha256 "11j7dy2pyn36czjzb1npmjyqrsh4kxzqpizkhp1jhjr2ijqaxk78"
     :source "https://www.nexusmods.com/morrowind/mods/45096"
     :data ("")
     :content ("Patch for Purists.esm")
     :openmw-min "0.51" :openmw-tested "0.51")

(mod morrowind-optimization-patch
     :archive "Morrowind Optimization Patch-45384-1-18-0-1751572864.7z"
     :sha256 "0wcx1fl5553phjqkqv28ka2yf52y0qf0z96icwzj3c8lcj2a2397"
     :source "https://www.nexusmods.com/morrowind/mods/45384"
     :data ("00 Core" "01 Lake Fjalding Anti-Suck" "03 Chuzei Fix")
     :content ("Lake Fjalding Anti-Suck.ESP" "chuzei_helm_no_neck.esp")
     :openmw-min "0.51" :openmw-tested "0.51")

(mod glow-in-the-dahrk
     :archive "Glow in the Dahrk-45886-3-3-0-1765851739.7z"
     :sha256 "1li6cf05l7say5jq4qg7dhalv07r30ziwhjw4dw6jyyix5y5cihj"
     :source "https://www.nexusmods.com/morrowind/mods/45886"
     :data ("00 Core" "01 Hi Res Window Texture Replacer"
            "07 Telvanni Tower Interior Glow OpenMW")
     :content ()
     :openmw-min "0.51" :openmw-tested "0.51")

(mod morrowind-enhanced-textures
     :archive "Morrowind Enhanced Textures 6.1-46221-6-1-1698010415.zip"
     :sha256 "0bz5r4cs2092llrandph6v5c6ll3d3p5035njlhckj40kybrq0iz"
     :source "https://www.nexusmods.com/morrowind/mods/46221"
     :data ("MET 6-1 main")
     :content ()
     :openmw-min "0.51" :openmw-tested "0.51")

(mod project-atlas
     :archive "Project Atlas-45399-0-7-5-1747751438.7z"
     :sha256 "1k0jqxxax5nkpy5llvskgkdwhpi2w7y0adl3grbq3rgvxp5sl04x"
     :source "https://www.nexusmods.com/morrowind/mods/45399"
     :data ("00 Core" "01 Textures - MET" "02 Urns - Smoothed"
            "03 Redware - Smoothed" "04 Emperor Parasols - Smoothed"
            "05 Wood Poles - Hi-Res Texture" "06 Glow in the Dahrk Patch"
            "09 BC Mushrooms - Smoothed")
     :content ()
     :openmw-min "0.51" :openmw-tested "0.51")

(mod creature-vfx-restoration
     :archive "Creature VFX restoration-46194-2-1577034545.zip"
     :sha256 "1ibzpiv00d9dqxij9xkz83d722kzk232jgyjvvhym4344z17zvr7"
     :source "https://www.nexusmods.com/morrowind/mods/46194"
     :data ("")
     :content ()
     :openmw-min "0.51" :openmw-tested "0.51")

(mod morrowind-comes-alive
     :archive "Morrowind Comes Alive-6006-8-2.7z"
     :sha256 "1a5ycvi93clwdd2z1y8xm4yai2arfxyp53ilv7p2f09f7h86zxkl"
     :source "https://www.nexusmods.com/morrowind/mods/6006"
     :data ("")
     :content ("MCA.esm")
     :openmw-min "0.51" :openmw-tested "0.51")

(mod fair-magicka-regen
     :archive "Fair Magicka Regen v2B - OpenMW Update-48018-1-0-1589321876.rar"
     :sha256 "05hlczs9bd8436iv8vy821gwcclihniyc5p8jxf0176qyw23hp8s"
     :source "https://www.nexusmods.com/morrowind/mods/48018"
     :data ("")
     :content ("Fair Magicka Regen 2.0b.esp")
     :openmw-min "0.51" :openmw-tested "0.51")

(load-order "Patch for Purists.esm"
            "MCA.esm"
            "Lake Fjalding Anti-Suck.ESP"
            "chuzei_helm_no_neck.esp"
            "Fair Magicka Regen 2.0b.esp")

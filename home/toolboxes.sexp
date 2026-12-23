;;; home/toolboxes.sexp — Toolbx containers of this machine.
;;;
;;; Pure data, read with `read' by home/toolbox.scm (never loaded or
;;; evaluated).  One form per container:
;;;   (toolbox NAME :image "REGISTRY/IMAGE" :tag "TAG")
;;; guix home reconfigure creates the missing ones, reports those that run
;;; another image (it never recreates or removes a container) and lists
;;; Toolbx containers that are not here.  Images: Fedora
;;; registry.fedoraproject.org/fedora-toolbox, Ubuntu quay.io/toolbx/ubuntu-toolbox,
;;; more at https://github.com/toolbx-images/images.

(toolbox lbug-gar :image "registry.fedoraproject.org/fedora-toolbox" :tag "45")
(toolbox graphar  :image "quay.io/toolbx/ubuntu-toolbox" :tag "24.04")
(toolbox spark    :image "quay.io/toolbx/ubuntu-toolbox" :tag "24.04")
(toolbox dev      :image "registry.fedoraproject.org/fedora-toolbox" :tag "45")

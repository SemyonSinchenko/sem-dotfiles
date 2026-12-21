;;; sem/packages/games.scm — games from Guix, fixed where the pin breaks them.

(define-module (sem packages games)
  #:use-module (guix packages)
  #:use-module (guix gexp)
  #:use-module (guix utils)
  #:use-module (gnu packages games))

(define %launchinfo-patch
  ;; Guix's patch with a header added, so that `guix lint' passes.
  (search-path %load-path
               "sem/packages/aux-files/warzone2100/warzone2100-unbundle-launchinfo.patch"))

(define-public warzone2100/fixed
  ;; Warzone 2100 4.7.0 does not build against the Vulkan headers of the
  ;; pin: Vulkan-Hpp dropped the alias ColorSpaceKHR::eVkColorspaceSrgbNonlinear,
  ;; whose current name is eSrgbNonlinear (same value).  Drop this variant
  ;; once the Guix package builds again.
  (package
    (inherit warzone2100)
    (source
     (origin
       (inherit (package-source warzone2100))
       (patches
        (map (lambda (patch)
               (if (and (string? patch)
                        (string-suffix? "/warzone2100-unbundle-launchinfo.patch" patch))
                   %launchinfo-patch
                   patch))
             (origin-patches (package-source warzone2100))))))
    (arguments
     (substitute-keyword-arguments (package-arguments warzone2100)
       ((#:phases phases)
        #~(modify-phases #$phases
            (add-after 'unpack 'fix-vulkan-colorspace-name
              (lambda _
                (substitute* "lib/ivis_opengl/gfx_api_vk.cpp"
                  (("eVkColorspaceSrgbNonlinear") "eSrgbNonlinear"))))))))))

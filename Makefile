# Makefile — entry points for the steps in README.md ("Restore").
#
# Thin wrappers: the work is done by bin/install-os.sh, bin/sysconfig-check.sh,
# bin/legacy-dotfiles.sh and guix.  `make help' lists the targets.
#
# OS (reboot between rebase/upgrade/rollback and verify):
#   make os-snapshot os-pin       before the first switch
#   make os-image                 build localhost/sem-silverblue:45
#   make os-rebase                switch to it (keeps rpm-ostree layers)
#   make os-verify                after the reboot
# guix home:
#   make home-build | home-reconfigure | home-rollback
#
# Variables:
#   BUILD_NETWORK=host   network of `podman build' RUN steps; podman's
#                        bridge network has no DNS on this host
#                        (resolv.conf → 127.0.0.53).  BUILD_NETWORK= for
#                        the podman default.
#   SEM_EMACS_CONFIG     the Emacs config while it is not in emacs/
#                        (default: ~/.local/share/emacs-config if present).
#   SNAPSHOT_DIR         where os-snapshot writes.

SHELL := bash
.SHELLFLAGS := -euo pipefail -c
.DEFAULT_GOAL := help

GUIX ?= guix
TM := $(GUIX) time-machine -C channels.scm --
BUILD_NETWORK ?= host
SNAPSHOT_DIR ?= $(HOME)/.local/state/sysconfig/os-snapshot-$(shell date +%Y%m%d-%H%M%S)

ifeq ($(origin SEM_EMACS_CONFIG),undefined)
  ifneq ($(wildcard $(HOME)/.local/share/emacs-config),)
    SEM_EMACS_CONFIG := $(HOME)/.local/share/emacs-config
  endif
endif
HOME_ENV := $(if $(SEM_EMACS_CONFIG),SEM_EMACS_CONFIG=$(SEM_EMACS_CONFIG))

.PHONY: help
help:                     ## list the targets
	@grep -hE '^[a-z-]+:.*## ' $(MAKEFILE_LIST) \
	  | awk -F':.*## ' '{printf "  %-18s %s\n", $$1, $$2}'

# ------------------------------------------------------------------ OS

.PHONY: os-snapshot os-pin os-preflight os-image rebuild-os-image os-rebase \
        os-verify os-upgrade os-rollback os-status os-deploy

os-snapshot:              ## save rpm-ostree and Flatpak state (for a rollback by hand)
	mkdir -p "$(SNAPSHOT_DIR)"
	rpm-ostree status --json > "$(SNAPSHOT_DIR)/ostree-status.json"
	rpm-ostree status -v     > "$(SNAPSHOT_DIR)/ostree-status.txt"
	flatpak list --app --columns=application,installation > "$(SNAPSHOT_DIR)/flatpak.tsv"
	@echo "snapshot: $(SNAPSHOT_DIR)"

os-pin:                   ## pin the booted deployment (kept by every update)
	sudo ostree admin pin 0
	sudo ostree admin status

os-preflight:             ## Silverblue 45, SELinux, free space, podman
	bin/install-os.sh preflight

os-image: os-preflight    ## build the OS image (podman build)
	BUILD_NETWORK=$(BUILD_NETWORK) bin/install-os.sh build

rebuild-os-image: os-image ## same as os-image

os-rebase:                ## rpm-ostree rebase onto the image; then reboot
	bin/install-os.sh rebase

os-deploy: os-image os-rebase ## os-image + os-rebase; then reboot and make os-verify

os-verify:                ## after the reboot: guix daemon, hello, gc --verify, AVC
	bin/install-os.sh verify

os-upgrade:               ## fresh base + rebuild + rpm-ostree upgrade; then reboot
	BUILD_NETWORK=$(BUILD_NETWORK) bin/install-os.sh upgrade

os-rollback:              ## rpm-ostree rollback; then reboot
	bin/install-os.sh rollback

os-status:                ## install-os phase journal and rpm-ostree status
	bin/install-os.sh status
	rpm-ostree status

# ----------------------------------------------------------- guix home

.PHONY: home-build home-reconfigure home-rollback dotfiles-backup check

home-build:               ## guix home build (changes nothing)
	$(HOME_ENV) $(TM) home build -L . home/home.scm

dotfiles-backup:          ## back up the old dotfiles (before the first reconfigure)
	bin/legacy-dotfiles.sh backup
	bin/legacy-dotfiles.sh status

home-reconfigure:         ## guix home reconfigure (changes ~)
	$(HOME_ENV) $(TM) home reconfigure -L . home/home.scm

home-rollback:            ## previous guix home generation
	$(GUIX) home roll-back

check:                    ## all repository checks (bin/sysconfig-check.sh)
	bin/sysconfig-check.sh

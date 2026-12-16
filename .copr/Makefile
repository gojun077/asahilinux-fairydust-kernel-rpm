# Entry point for COPR's "make_srpm" source method, which runs
#   make -f <clone>/.copr/Makefile srpm outdir=<dir> spec=<spec>
# as root in a fresh Fedora chroot with network access.
TOP := $(abspath $(dir $(lastword $(MAKEFILE_LIST)))/..)

srpm:
	@test -n "$(outdir)" || { echo 'COPR outdir is required' >&2; exit 1; }
	dnf -y install curl jq make rpm-build rpmdevtools
	$(MAKE) -C "$(TOP)" srpm OUTDIR="$(outdir)"

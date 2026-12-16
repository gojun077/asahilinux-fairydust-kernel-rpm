# Makefile for the asahilinux-fairydust-kernel COPR package
# Created on: Tue 15 Dec 2026
# Created by: gopeterjun@naver.com

SPEC_FILE = SPECS/kernel-fairydust.spec
TOP_DIR = $(shell pwd)
TMP_DIR = $(TOP_DIR)/tmp
# COPR's make_srpm passes its own output directory as OUTDIR.
OUTDIR ?= $(TOP_DIR)/SRPMS

REQUIRED_BINS := rpmbuild rpmspec spectool curl jq

RPMBUILD = rpmbuild --define "_topdir $(TOP_DIR)" \
	--define "_sourcedir $(TOP_DIR)/SOURCES" \
	--define "_specdir $(TOP_DIR)/SPECS" \
	--define "_srcrpmdir $(OUTDIR)" \
	--define "_tmppath $(TMP_DIR)"

.PHONY: all help test lint check-upstream update sources srpm prep clean

all: srpm

test:
	@for bin in $(REQUIRED_BINS); do \
		type $$bin >/dev/null || { echo "ERROR: $$bin not found in PATH"; exit 1; }; \
	done
	@echo "All required binaries found: $(REQUIRED_BINS)"
	@bash scripts/test-update.sh

# Lint the GitHub Actions workflows (actionlint also shellchecks their run:
# steps) and the update script.
lint:
	@actionlint
	@shellcheck scripts/*.sh
	@echo "actionlint and shellcheck passed."

# Fail when the spec does not pin the current fairydust head.
check-upstream:
	@set -e; \
	pinned=$$(sed -n -E 's/^%(global|define) fairydust_commit (.*)$$/\2/p' $(SPEC_FILE)); \
	json=$$(curl -fsSL https://api.github.com/repos/AsahiLinux/linux/commits/fairydust); \
	head=$$(printf '%s' "$$json" | jq -er '.sha | select(test("^[0-9a-f]{40}$$"))'); \
	test -n "$$head"; \
	if [ "$$pinned" != "$$head" ]; then \
		echo "$(SPEC_FILE) pins fairydust $$pinned, but the branch head is $$head. Run 'make update'." >&2; \
		exit 1; \
	fi; \
	echo "$(SPEC_FILE) pins the fairydust head $$head."

# Pin the spec to the current fairydust head (what the GitHub workflow runs).
update:
	@scripts/update-fairydust.sh

# Download the fairydust tarball (Source0) into SOURCES/.
sources: test
	@spectool -g -C $(TOP_DIR)/SOURCES $(SPEC_FILE)

srpm: sources
	@mkdir -p $(TMP_DIR) "$(OUTDIR)"
	@$(RPMBUILD) -bs $(SPEC_FILE)

# Run only %prep (unpack, patch, generate and check configs) in a mock
# chroot with the spec's BuildRequires, as COPR would. Much quicker than a
# full build.
MOCK_CHROOT ?= fedora-45-aarch64
prep: srpm
	@srpm=$$(ls -t $(OUTDIR)/kernel-*.src.rpm | head -n1); \
	mock -r $(MOCK_CHROOT) --installdeps "$$srpm" && \
	mock -r $(MOCK_CHROOT) --copyin "$$srpm" /builddir/ && \
	mock -r $(MOCK_CHROOT) --unpriv --chroot "rpmbuild -rp /builddir/$$(basename $$srpm)"

clean:
	@rm -rf BUILD BUILDROOT RPMS SRPMS $(TMP_DIR)

help:
	@echo "  make test            - Check SRPM tools and test the updater."
	@echo "  make lint            - Run actionlint on workflows and shellcheck on scripts."
	@echo "  make check-upstream  - Fail if the spec does not pin the fairydust head."
	@echo "  make update          - Pin the spec to the fairydust head."
	@echo "  make sources         - Download the fairydust tarball into SOURCES/."
	@echo "  make srpm            - Build the source RPM into SRPMS/ (or OUTDIR)."
	@echo "  make prep            - Run %prep only (unpack, patch, check configs) in mock."
	@echo "  make clean           - Remove rpmbuild output and tmp/."

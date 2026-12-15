# Agent Instructions

This repository packages the AsahiLinux/linux `fairydust` kernel branch (https://github.com/AsahiLinux/linux/tree/fairydust) as Fedora Asahi Remix `kernel-fairydust-16k` RPMs, which install beside the stock `kernel-16k` packages, built by the Fedora COPR project `archjun/asahilinux-fairydust-kernel`. `README.org` explains the design.

## Scope And Safety

- Keep edits minimal and packaging-focused. `SPECS/kernel-fairydust.spec` and `SOURCES/` are the Fedora Asahi Remix kernel packaging; change only what fairydust needs, so the next import of newer Asahi packaging stays a reviewable diff.
- The first commit, and each later "Import Fedora Asahi Remix kernel" commit, is unmodified upstream packaging. Keep fairydust changes in separate commits.
- Do not commit rpmbuild output (`BUILD/`, `BUILDROOT/`, `RPMS/`, `SRPMS/`), downloaded tarballs (`SOURCES/linux-*.tar.gz`), `tmp/`, or `*.log`.
- Do not hand-edit the `fairydust_*`, version, `patchlevel` or `kversion` macros to follow upstream; run `make update` (`scripts/update-fairydust.sh`), which the scheduled GitHub workflow also runs. Bump `fairydust_rel` by hand only for packaging changes to the same snapshot.
- COPR writes (`copr-cli create`, `modify`, `add-package-scm`, `build`, `delete*`), pushes to GitHub, and webhook changes affect public state; get the owner's approval first.
- Keep `package_name` as `kernel-fairydust`: dnf's `installonly_limit` counts each package name, so a distinct name is what keeps a stock kernel installed. The config sources and changelog file are named after it.
- Preserve the org-mode style of `README.org`.

## Verification

- Script, workflow or Makefile changes: `make lint` (actionlint and shellcheck), `make test`, `make check-upstream`.
- Spec changes: `rpmspec -q --srpm SPECS/kernel-fairydust.spec`, then `make prep`, which runs only `%prep` (unpack, patch, generate and check configs) in a `fedora-45-aarch64` mock chroot with the spec's BuildRequires. It takes several minutes; do not run a full local kernel build unless the owner asks.
- COPR: `copr-cli list-builds archjun/asahilinux-fairydust-kernel` and the build logs. If `copr-cli` returns authentication or non-JSON errors, check the token expiry in `~/.config/copr` before changing packaging.

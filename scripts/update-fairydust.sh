#!/usr/bin/env bash
# Pin SPECS/kernel-fairydust.spec to the current head of the AsahiLinux/linux fairydust
# branch: commit, commit date, kernel version, and a %changelog entry.
# Prints nothing to change and exits 0 when the spec already has that head.
#
# Needs only bash, curl, jq, sed and GNU date, so it runs on a plain CI runner.
# Set GH_TOKEN (or GITHUB_TOKEN) to avoid GitHub's anonymous API rate limit.
set -euo pipefail

REPO="${FAIRYDUST_REPO:-AsahiLinux/linux}"
BRANCH="${FAIRYDUST_BRANCH:-fairydust}"
SPEC="${SPEC:-$(dirname "$0")/../SPECS/kernel-fairydust.spec}"
AUTHOR="${CHANGELOG_AUTHOR:-Peter Jun Koh <gopeterjun@naver.com>}"

die() { echo "ERROR: $*" >&2; exit 1; }

token="${GH_TOKEN:-${GITHUB_TOKEN:-}}"
curl_gh() {
    curl -fsSL ${token:+-H "Authorization: Bearer $token"} "$@"
}

spec_macro() {
    sed -n -E "s/^%(global|define) $1 (.*)$/\2/p" "$SPEC" | head -n1
}

set_macro() {
    grep -q -E "^%(global|define) $1 " "$SPEC" || die "$SPEC has no $1 macro"
    sed -i -E "s|^(%(global\|define) $1 ).*$|\1$2|" "$SPEC"
}

head_json=$(curl_gh "https://api.github.com/repos/$REPO/commits/$BRANCH")
commit=$(jq -r '.sha' <<<"$head_json")
committed=$(jq -r '.commit.committer.date' <<<"$head_json")
[[ "$commit" =~ ^[0-9a-f]{40}$ && "$committed" != null ]] \
    || die "could not read $REPO $BRANCH head from the GitHub API"

old_commit=$(spec_macro fairydust_commit)
if [[ "$commit" == "$old_commit" ]]; then
    echo "$SPEC already pins $REPO $BRANCH at ${commit:0:12}"
    exit 0
fi

makefile=$(curl_gh "https://raw.githubusercontent.com/$REPO/$commit/Makefile")
mk() { sed -n -E "s/^$1 = ?(.*)$/\1/p" <<<"$makefile" | head -n1; }
version=$(mk VERSION) patchlevel=$(mk PATCHLEVEL) sublevel=$(mk SUBLEVEL) extra=$(mk EXTRAVERSION)
[[ "$version" =~ ^[0-9]+$ && "$patchlevel" =~ ^[0-9]+$ && "$sublevel" =~ ^[0-9]+$ ]] \
    || die "could not read the kernel version from $REPO $commit Makefile"
# The spec's version macros assume a released kernel, not an -rc snapshot.
[[ -z "$extra" ]] || die "fairydust $commit is $version.$patchlevel.$sublevel$extra; -rc bases need spec changes"
kver="$version.$patchlevel.$sublevel"

# RPM compares Version before Release. Both versions are numeric triples.
old_version=$(spec_macro specversion)
[[ "$old_version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "invalid pinned version"
printf '%s\n' "$old_version" "$kver" | sort -VC || die "kernel version would go backwards: $old_version to $kver"
date=$(date -u -d "$committed" +%Y%m%d)
old_date=$(spec_macro fairydust_date)
old_rel=$(spec_macro fairydust_rel)
if [[ "$kver" != "$old_version" ]]; then
    rel=1
elif [[ "$date" < "$old_date" ]]; then
    die "fairydust $commit is dated $date, before the pinned $old_date; the RPM release would go backwards"
elif [[ "$date" == "$old_date" ]]; then
    rel=$((old_rel + 1))
else
    rel=1
fi

set_macro fairydust_commit "$commit"
set_macro fairydust_date "$date"
set_macro fairydust_rel "$rel"
set_macro specrpmversion "$kver"
set_macro specversion "$kver"
set_macro tarfile_release "$kver"
set_macro patchversion "$version.$patchlevel"
set_macro kversion "$version"
set_macro patchlevel "$patchlevel"

nvr="$kver-$date.$rel.fairydust"
entry="* $(LC_ALL=C date -u +'%a %b %d %Y') $AUTHOR - $nvr\\
- Update to AsahiLinux/linux fairydust ${commit:0:12} (kernel $kver)\\
"
sed -i "/^%changelog$/a $entry" "$SPEC"

echo "Pinned $REPO $BRANCH ${commit:0:12} as kernel-fairydust-16k-$nvr"

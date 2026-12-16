#!/usr/bin/env bash
# Exercise the updater on a disposable spec without contacting GitHub.
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export SPEC="$tmp/kernel.spec"
sed -E 's/^%define specversion .*/%define specversion 7.3.8/;
        s/^%global fairydust_date .*/%global fairydust_date 20261207/;
        s/^%global fairydust_rel .*/%global fairydust_rel 3/' SPECS/kernel-fairydust.spec > "$tmp/base"

curl() {
    case "${!#}" in
        */Makefile) printf 'VERSION = 7\nPATCHLEVEL = 3\nSUBLEVEL = %s\nEXTRAVERSION = %s\n' "$sublevel" "$extra" ;;
        *) printf '{"sha":"%040d","commit":{"committer":{"date":"2026-12-%sT00:00:00Z"}}}\n' 1 "$day" ;;
    esac
}
export -f curl

check() {
    export sublevel=$1 day=$2 extra=${4:-}
    cp -f "$tmp/base" "$SPEC"
    if scripts/update-fairydust.sh > "$tmp/out" 2>&1; then
        grep -Fq "kernel-fairydust-16k-7.3.$1-202612$2.$3.fairydust" "$tmp/out"
        grep -qx "%define specversion 7.3.$1" "$SPEC"
        grep -qx "%global fairydust_rel $3" "$SPEC"
    else
        [[ $3 == reject ]]
        cmp "$SPEC" "$tmp/base"
    fi
}

check 7 08 reject
check 8 06 reject
check 8 07 4
check 8 08 1
check 10 06 1
check 10 08 reject -rc1

#!/usr/bin/env sh
set -eu
state="$(git status --porcelain=v1 --untracked-files=normal --ignore-submodules=none)"
if [ -n "$state" ]; then
    echo "release checks require a clean working tree and index" >&2
    exit 1
fi
if [ "${1:-}" ] && [ "$(git rev-parse HEAD)" != "$1" ]; then
    echo "candidate commit changed during checks" >&2
    exit 1
fi

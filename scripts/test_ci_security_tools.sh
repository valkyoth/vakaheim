#!/usr/bin/env sh
set -eu
installer="$(pwd)/scripts/ci_security_tools.sh"
fixture="$(mktemp -d)"
trap 'rm -rf "$fixture"' EXIT
cd "$fixture"
mkdir scripts
export RUNNER_TEMP="$fixture" GITHUB_PATH="$fixture/path"
export PATH="$fixture:$PATH"
printf '%s\n' '#!/bin/sh' 'for dest do :; done' 'cp payload "$dest"' > curl
chmod +x curl
printf '%s\n' '#!/bin/sh' 'touch executed' 'echo "fixture 1"' > payload
lock=scripts/ci-tools.lock
printf 'fixture 1 %s https://fixture raw\n' "$(sha256sum payload | cut -d' ' -f1)" > "$lock"
sh "$installer"
test -x "$(cat path)/fixture"
rm executed path
echo changed >> payload
if sh "$installer"; then exit 1; fi
test ! -e executed
test ! -e path

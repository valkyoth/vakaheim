#!/usr/bin/env sh
set -eu
bin="$(mktemp -d "${RUNNER_TEMP:?}/vakaheim-tools.XXXXXXXX")"
while read -r tool version digest url member; do
    curl --fail --silent --show-error --location --proto '=https' --proto-redir '=https' "$url" -o "$bin/download"
    printf '%s  %s\n' "$digest" "$bin/download" | sha256sum --check --status
    if [ "$member" = raw ]; then
        mv "$bin/download" "$bin/$tool"
    else
        tar -xzOf "$bin/download" "$member" > "$bin/$tool"
    fi
    chmod 755 "$bin/$tool"
    output="$("$bin/$tool" --version)"
    test "${output##* }" = "$version"
done < scripts/ci-tools.lock
printf '%s\n' "$bin" >> "${GITHUB_PATH:?}"

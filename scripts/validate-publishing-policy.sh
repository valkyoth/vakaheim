#!/usr/bin/env sh
set -eu

failed=0
for manifest in crates/*/Cargo.toml; do
    if ! grep -q '^publish = false$' "$manifest"; then
        echo "$manifest must set publish = false" >&2
        failed=1
    fi
done

metadata="$(cargo metadata --format-version 1 --all-features --locked --offline)"
printf '%s\n' "$metadata" | python3 -c '
import json, pathlib, sys
m = json.load(sys.stdin)
root = pathlib.Path(m["workspace_root"]).resolve()
members = set(m["workspace_members"])
for p in m["packages"]:
    if p["id"] not in members or not pathlib.Path(p["manifest_path"]).resolve().is_relative_to(root):
        sys.exit("dependency outside the local workspace: " + p["name"])
'
if printf '%s\n' "$metadata" | grep -Eq '"source":"(registry|git)\+'; then
    echo "third-party registry or git package found in Cargo metadata" >&2
    failed=1
fi

if printf '%s\n' "$metadata" | grep -Eq '"publish":(null|\[[^]]+\])'; then
    echo "one or more workspace packages are publishable" >&2
    failed=1
fi

if rg -n '(^|[[:space:]])cargo[[:space:]]+publish|crates\.io/api/v1/crates/new' . \
    --glob '!docs/initial-idea.md' --glob '!docs/*.md' --glob '!README.md' \
    --glob '!target/**'; then
    echo "repository automation must not publish crates" >&2
    failed=1
fi

exit "$failed"

#!/usr/bin/env sh
set -eu

gate="$(pwd)/scripts/validate-release-readiness.sh"
fixture="$(mktemp -d)"
trap 'rm -rf "$fixture"' EXIT
cd "$fixture"
git init -q repo
cd repo
git config user.name Fixture
git config user.email fixture@example.invalid
mkdir -p release-notes security/pentest
touch release-notes/RELEASE_NOTES_0.1.0.md
git add release-notes
git commit -qm foundation --no-gpg-sign
parent="$(git rev-parse HEAD)"
report=security/pentest/v0.1.0.md
write_report() {
    printf 'Status: PASS\nReviewed-Commit: %s\nTester: %s\nScope: foundation\nDate: 2026-12-04\n' "$1" "$2" > "$report"
    git add "$report"
}
reject() {
    if "$gate" v0.1.0; then echo "unexpected acceptance: $1" >&2; exit 1; fi
}
write_report "$parent" "Codex Daybreak Blue on Medium"
git commit -qm report --no-gpg-sign
"$gate" v0.1.0
touch scratch
reject untracked
rm scratch
notes=release-notes/RELEASE_NOTES_0.1.0.md
echo changed >> "$notes"
reject modified
git add "$notes"
reject staged
git restore --source=HEAD --staged --worktree "$notes"
"$gate" v0.1.0
if sh "$(dirname "$gate")/check_release_tree.sh" "$parent"; then exit 1; fi
write_report "$parent" '  '
git commit -q --amend --no-edit --no-gpg-sign
reject missing-tool
write_report "$(git rev-parse HEAD)" reviewer
git commit -q --amend --no-edit --no-gpg-sign
reject wrong-parent

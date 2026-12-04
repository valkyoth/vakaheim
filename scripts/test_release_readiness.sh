#!/usr/bin/env sh
set -eu

gate="$(pwd)/scripts/validate-release-readiness.sh"
fixture="$(mktemp -d)"
trap 'rm -rf "$fixture"' EXIT
cd "$fixture"
ssh-keygen -q -t ed25519 -N '' -f tester
export VAKAHEIM_TESTER_SIGNERS="$fixture/allowed"
export VAKAHEIM_TESTER_REVOKED="$fixture/revoked"
printf 'reviewer namespaces="git" %s\n' "$(cat tester.pub)" > allowed
: > revoked
git init -q repo
cd repo
git config user.name Fixture
git config user.email fixture@example.invalid
git config gpg.format ssh
git config user.signingkey "$fixture/tester"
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
write_report "$parent" reviewer
git commit -qm report --no-gpg-sign
reject unsigned
git commit -qS --amend --no-edit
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
cp "$fixture/tester.pub" "$VAKAHEIM_TESTER_REVOKED"
reject revoked
: > "$VAKAHEIM_TESTER_REVOKED"
write_report "$parent" stranger
git commit -qS --amend --no-edit
reject principal
write_report "$(git rev-parse HEAD)" reviewer
git commit -qS --amend --no-edit
reject wrong-parent
write_report "$parent" reviewer
git commit -qS --amend --no-edit
: > "$VAKAHEIM_TESTER_SIGNERS"
reject untrusted

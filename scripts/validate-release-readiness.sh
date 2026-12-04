#!/usr/bin/env sh
set -eu

tag="${1:-}"
sh "$(dirname "$0")/check_release_tree.sh"
case "$tag" in
    v[0-9]*.[0-9]*.[0-9]*) ;;
    *)
        echo "usage: scripts/validate-release-readiness.sh vX.Y.Z" >&2
        exit 2
        ;;
esac

printf '%s\n' "$tag" | grep -Exq 'v[0-9]+\.[0-9]+\.[0-9]+(-rc\.[0-9]+)?'
version="${tag#v}"
release_notes="release-notes/RELEASE_NOTES_${version}.md"
pentest_report="security/pentest/${tag}.md"

if git rev-parse -q --verify "refs/tags/${tag}" >/dev/null; then
    echo "tag already exists locally: ${tag}" >&2
    exit 1
fi
if [ -f PENTEST.md ]; then
    echo "root PENTEST.md must be resolved and removed" >&2
    exit 1
fi
if [ ! -f "$release_notes" ]; then
    echo "missing release notes: $release_notes" >&2
    exit 1
fi
if [ ! -f "$pentest_report" ]; then
    echo "missing passing pentest report: $pentest_report" >&2
    exit 1
fi
if ! git cat-file -e "HEAD:${pentest_report}" 2>/dev/null; then
    echo "pentest report must be committed in the tag candidate" >&2
    exit 1
fi
test "$(git rev-list --parents -n1 HEAD | wc -w)" -eq 2
test "$(git ls-tree HEAD -- "$pentest_report" | cut -d' ' -f1)" = 100644
git diff --quiet HEAD -- "$pentest_report"
report_path="$pentest_report"
pentest_report="$(mktemp)"
trap 'rm -f "$pentest_report"' EXIT
git show "HEAD:$report_path" > "$pentest_report"
for field in Status Reviewed-Commit Tester Scope Date; do
    test "$(grep -c "^$field:" "$pentest_report")" -eq 1
done
grep -q '^Status: PASS$' "$pentest_report"
grep -Eq '^Reviewed-Commit: [0-9a-f]{40}$' "$pentest_report"
grep -Eq '^Tester: .+' "$pentest_report"
grep -Eq '^Scope: .+' "$pentest_report"
grep -Eq '^Date: [0-9]{4}-[0-9]{2}-[0-9]{2}$' "$pentest_report"

reviewed_commit="$(sed -n 's/^Reviewed-Commit: //p' "$pentest_report")"
if ! git cat-file -e "${reviewed_commit}^{commit}" 2>/dev/null; then
    echo "reviewed commit not found: $reviewed_commit" >&2
    exit 1
fi
head_parent="$(git rev-parse HEAD^)"
if [ "$reviewed_commit" != "$head_parent" ]; then
    echo "reviewed commit must be the first parent of the report commit" >&2
    exit 1
fi

changed_paths="$(git diff --name-only "$reviewed_commit" HEAD)"
if [ "$changed_paths" != "$report_path" ]; then
    echo "report commit may change only $pentest_report" >&2
    exit 1
fi

# Trust inputs come from the release operator's offline trust store.
: "${VAKAHEIM_TESTER_SIGNERS:?set the trusted OpenSSH allowed-signers file}"
: "${VAKAHEIM_TESTER_REVOKED:?set the current revoked public keys file}"
test -r "$VAKAHEIM_TESTER_SIGNERS" && test -r "$VAKAHEIM_TESTER_REVOKED" || exit 1
tester="$(sed -n 's/^Tester: //p' "$pentest_report")"
case "$tester" in ''|*[!a-zA-Z0-9@._+-]*) exit 1 ;; esac
result="$(git -c gpg.ssh.allowedSignersFile="$VAKAHEIM_TESTER_SIGNERS" \
    -c gpg.ssh.revocationFile="$VAKAHEIM_TESTER_REVOKED" \
    log -1 --format='%G? %GS' HEAD)"
git cat-file commit HEAD | sed '/^$/q' | grep -Fxq 'gpgsig -----BEGIN SSH SIGNATURE-----'
test "$result" = "G $tester"

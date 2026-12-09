#!/usr/bin/env bash
# Every secret Flux applies must be a SealedSecret: a plain Kubernetes Secret
# in Git would publish its value. This renders each path Flux applies and
# fails if the output contains `kind: Secret`.
# Run from the repo root, with kubectl installed: bash tests/secrets-are-sealed.test.sh
set -uo pipefail

cd "$(dirname "$0")/.."
failures=0

# Prints the plain Secrets in a rendered path; exits 1 if there are any.
plain_secrets() {
  local rendered
  rendered=$(kubectl kustomize "$1") || { echo "kubectl kustomize $1 failed" >&2; return 2; }
  # Within one document, `kind:` at column 0 names the object; match only Secret.
  if printf '%s\n' "$rendered" | grep -E '^kind:[[:space:]]*Secret[[:space:]]*$' >/dev/null; then
    printf '%s\n' "$rendered" | awk '/^---/{k=""} /^kind:/{k=$2} k=="Secret" && /^  name:/{print "  Secret/" $2; k=""}'
    return 1
  fi
  return 0
}

# The paths Flux applies (see clusters/apollo/*.yaml).
for path in clusters/apollo/flux-system infrastructure/controllers/apollo apps/apollo; do
  if out=$(plain_secrets "$path"); then
    echo "ok:   $path has no plain Secrets"
  else
    echo "FAIL: $path contains plain Secrets:"; echo "$out"
    failures=$((failures + 1))
  fi
done

# The check itself must catch a plain Secret, or the loop above proves nothing.
if plain_secrets tests/fixtures/plain-secret >/dev/null; then
  echo "FAIL: the plain Secret in tests/fixtures/plain-secret was not detected"
  failures=$((failures + 1))
else
  echo "ok:   the fixture's plain Secret is detected"
fi

if [ "$failures" -gt 0 ]; then
  echo "$failures check(s) failed"
  exit 1
fi
echo "All checks passed"
